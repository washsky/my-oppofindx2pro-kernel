// SPDX-License-Identifier: GPL-2.0-only
/*
 * PDEM30 diagnostic candidate:
 *  - Deep-copy Service Locator domain_list before pd_locator_work frees it.
 *  - Replay the cached framework state to notifiers registered after the
 *    asynchronous lookup completed (q6_pdr_dlkm loads before q6_notifier).
 *  - Validate the cached entry before registering a PDR service notifier.
 */
#include <linux/module.h>
#include <linux/slab.h>
#include <linux/mutex.h>
#include <linux/limits.h>
#include <linux/stddef.h>
#include <linux/string.h>
#include <linux/err.h>
#include <soc/qcom/service-locator.h>
#include <soc/qcom/service-notifier.h>
#include "audio_pdr.h"

static struct pd_qmi_client_data audio_pdr_services[AUDIO_PDR_DOMAIN_MAX] = {
	{
		.client_name = "audio_pdr_adsp",
		.service_name = "avs/audio"
	}
};

/* The service-locator owns/frees pd_qmi_client_data.domain_list. */
static struct servreg_loc_entry_v01
	audio_pdr_domain_list[AUDIO_PDR_DOMAIN_MAX][QMI_SERVREG_LOC_LIST_LENGTH_V01];

struct srcu_notifier_head audio_pdr_cb_list;
static DEFINE_MUTEX(audio_pdr_notify_lock);
static DEFINE_MUTEX(audio_pdr_data_lock);
static bool audio_pdr_state_valid;
static unsigned long audio_pdr_state = AUDIO_PDR_FRAMEWORK_DOWN;
static u32 audio_pdr_generation;

static int audio_pdr_locator_callback(struct notifier_block *this,
				      unsigned long opcode, void *data)
{
	struct pd_qmi_client_data *pd = data;
	struct servreg_loc_entry_v01 *entry;
	unsigned long pdr_state = AUDIO_PDR_FRAMEWORK_DOWN;
	bool valid_entry = false;

	if (opcode != LOCATOR_UP && opcode != LOCATOR_DOWN) {
		pr_warn("%s: ignoring unknown locator opcode 0x%lx\n",
			__func__, opcode);
		return NOTIFY_DONE;
	}

	/*
	 * Serialize state publication with audio_pdr_register(). This avoids
	 * both a lost initial notification and a register-vs-callback race.
	 */
	mutex_lock(&audio_pdr_notify_lock);
	mutex_lock(&audio_pdr_data_lock);

	if (opcode == LOCATOR_UP && pd) {
		/* Copy only scalar/inline fields; never retain the owned pointer. */
		memcpy(&audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP], pd,
		       offsetof(struct pd_qmi_client_data, domain_list));
		audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].domain_list = NULL;

		if (pd->total_domains == 1 && pd->domain_list) {
			entry = &pd->domain_list[0];
			valid_entry = entry->name[0] &&
				/* service-notifier stores paths in 64-byte arrays */
				memchr(entry->name, '\0',
				       QMI_SERVREG_LOC_NAME_LENGTH_V01) &&
				entry->instance_id;
		}

		if (valid_entry) {
			memcpy(&audio_pdr_domain_list[AUDIO_PDR_DOMAIN_ADSP][0],
			       entry,
			       sizeof(struct servreg_loc_entry_v01));
			audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].domain_list =
				&audio_pdr_domain_list[AUDIO_PDR_DOMAIN_ADSP][0];
			pdr_state = AUDIO_PDR_FRAMEWORK_UP;
			pr_info("%s: copied PDR domain %s instance %u\n",
				__func__,
				audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].
					domain_list[0].name,
				audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].
					domain_list[0].instance_id);
		} else {
			audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].domain_list =
				NULL;
			pr_err("%s: invalid domain list count=%d list=%p\n",
			       __func__, pd->total_domains, pd->domain_list);
		}
	} else {
		audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].total_domains = 0;
		audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].db_rev_count = 0;
		audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].domain_list = NULL;
		pr_debug("%s: Service %s is down (opcode=0x%lx)\n",
			 __func__,
			 audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].service_name,
			 opcode);
	}

	audio_pdr_state = pdr_state;
	audio_pdr_state_valid = true;
	audio_pdr_generation++;
	mutex_unlock(&audio_pdr_data_lock);

	srcu_notifier_call_chain(&audio_pdr_cb_list, pdr_state, NULL);
	mutex_unlock(&audio_pdr_notify_lock);
	return NOTIFY_OK;
}

static struct notifier_block audio_pdr_locator_nb = {
	.notifier_call = audio_pdr_locator_callback,
	.priority = 0,
};

int audio_pdr_register(struct notifier_block *nb)
{
	int ret;
	bool replay;
	unsigned long state;

	if (!nb || !nb->notifier_call) {
		pr_err("%s: Notifier block/callback is NULL\n", __func__);
		return -EINVAL;
	}

	mutex_lock(&audio_pdr_notify_lock);
	ret = srcu_notifier_chain_register(&audio_pdr_cb_list, nb);
	if (!ret) {
		mutex_lock(&audio_pdr_data_lock);
		replay = audio_pdr_state_valid;
		state = audio_pdr_state;
		mutex_unlock(&audio_pdr_data_lock);

		/*
		 * If the one-shot locator callback already ran, replay its
		 * result to this late subscriber. The notify mutex serializes
		 * replay with locator state publication and deregistration.
		 * Subscribers must not recursively register/deregister from
		 * their own callback, as with SRCU notifier callbacks.
		 */
		if (replay)
			nb->notifier_call(nb, state, NULL);
	}
	mutex_unlock(&audio_pdr_notify_lock);
	return ret;
}
EXPORT_SYMBOL(audio_pdr_register);

int audio_pdr_deregister(struct notifier_block *nb)
{
	int ret;

	if (!nb || !nb->notifier_call) {
		pr_err("%s: Notifier block/callback is NULL\n", __func__);
		return -EINVAL;
	}

	/* Serialize with direct late-subscriber replay in audio_pdr_register(). */
	mutex_lock(&audio_pdr_notify_lock);
	ret = srcu_notifier_chain_unregister(&audio_pdr_cb_list, nb);
	mutex_unlock(&audio_pdr_notify_lock);
	return ret;
}
EXPORT_SYMBOL(audio_pdr_deregister);

void *audio_pdr_service_register(int domain_id,
				 struct notifier_block *nb, int *curr_state)
{
	void *handle;
	char pd_path[QMI_SERVREG_LOC_NAME_LENGTH_V01 + 1];
	u32 instance_id;
	u32 generation;

	if (domain_id < 0 || domain_id >= AUDIO_PDR_DOMAIN_MAX ||
	    !nb || !nb->notifier_call || !curr_state)
		return ERR_PTR(-EINVAL);

	mutex_lock(&audio_pdr_data_lock);
	if (!audio_pdr_state_valid ||
	    audio_pdr_state != AUDIO_PDR_FRAMEWORK_UP ||
	    audio_pdr_services[domain_id].total_domains != 1 ||
	    !audio_pdr_services[domain_id].domain_list) {
		mutex_unlock(&audio_pdr_data_lock);
		pr_err("%s: PDR service data is not valid/up\n", __func__);
		return ERR_PTR(-ENODEV);
	}

	strlcpy(pd_path, audio_pdr_services[domain_id].domain_list[0].name,
		sizeof(pd_path));
	instance_id =
		audio_pdr_services[domain_id].domain_list[0].instance_id;
	generation = audio_pdr_generation;
	mutex_unlock(&audio_pdr_data_lock);

	if (!instance_id || instance_id > INT_MAX || !pd_path[0])
		return ERR_PTR(-EINVAL);

	handle = service_notif_register_notifier(pd_path, instance_id,
						 nb, curr_state);
	if (IS_ERR_OR_NULL(handle)) {
		pr_err("%s: Failed to register for service %s, instance %u\n",
		       __func__, pd_path, instance_id);
		return handle ? handle : ERR_PTR(-EINVAL);
	}

	/* Reject a handle created from a locator snapshot invalidated in flight. */
	mutex_lock(&audio_pdr_data_lock);
	if (!audio_pdr_state_valid ||
	    audio_pdr_state != AUDIO_PDR_FRAMEWORK_UP ||
	    generation != audio_pdr_generation) {
		mutex_unlock(&audio_pdr_data_lock);
		service_notif_unregister_notifier(handle, nb);
		pr_warn("%s: locator state changed while registering %s\n",
			__func__, pd_path);
		return ERR_PTR(-ENODEV);
	}
	mutex_unlock(&audio_pdr_data_lock);
	return handle;
}
EXPORT_SYMBOL(audio_pdr_service_register);

int audio_pdr_service_deregister(void *service_handle,
				 struct notifier_block *nb)
{
	int ret;

	if (IS_ERR_OR_NULL(service_handle) || !nb || !nb->notifier_call)
		return -EINVAL;

	ret = service_notif_unregister_notifier(service_handle, nb);
	if (ret < 0)
		pr_err("%s: Failed to deregister service ret %d\n",
		       __func__, ret);
	return ret;
}
EXPORT_SYMBOL(audio_pdr_service_deregister);

static int __init audio_pdr_subsys_init(void)
{
	srcu_init_notifier_head(&audio_pdr_cb_list);
	return 0;
}

static int __init audio_pdr_late_init(void)
{
	int ret;

	audio_pdr_subsys_init();
	ret = get_service_location(
		audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].client_name,
		audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].service_name,
		&audio_pdr_locator_nb);
	if (ret < 0) {
		pr_err("%s get_service_location failed ret %d\n",
		       __func__, ret);
		mutex_lock(&audio_pdr_notify_lock);
		mutex_lock(&audio_pdr_data_lock);
		audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].total_domains = 0;
		audio_pdr_services[AUDIO_PDR_DOMAIN_ADSP].domain_list = NULL;
		audio_pdr_state = AUDIO_PDR_FRAMEWORK_DOWN;
		audio_pdr_state_valid = true;
		audio_pdr_generation++;
		mutex_unlock(&audio_pdr_data_lock);
		srcu_notifier_call_chain(&audio_pdr_cb_list,
					 AUDIO_PDR_FRAMEWORK_DOWN, NULL);
		mutex_unlock(&audio_pdr_notify_lock);
	}
	return ret;
}
module_init(audio_pdr_late_init);

static void __exit audio_pdr_late_exit(void)
{
}
module_exit(audio_pdr_late_exit);

MODULE_DESCRIPTION("PDR framework driver (safe domain-list lifetime)");
MODULE_LICENSE("GPL v2");

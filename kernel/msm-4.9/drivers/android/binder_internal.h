/* SPDX-License-Identifier: GPL-2.0 */
#ifndef _LINUX_BINDER_INTERNAL_H
#define _LINUX_BINDER_INTERNAL_H

#include <linux/fs.h>
#include <linux/init.h>
#include <linux/list.h>
#include <linux/miscdevice.h>
#include <linux/mutex.h>
#include <linux/refcount.h>
#include <linux/types.h>
#include <linux/uidgid.h>

struct binder_node;

struct binder_context {
	struct binder_node *binder_context_mgr_node;
	struct mutex context_mgr_node_lock;
	kuid_t binder_context_mgr_uid;
	const char *name;
};

struct binder_device {
	struct hlist_node hlist;
	struct miscdevice miscdev;
	struct binder_context context;
	struct inode *binderfs_inode;
	refcount_t ref;
	bool is_binderfs;
};

extern const struct file_operations binder_fops;
extern char *binder_devices_param;
void binder_device_put(struct binder_device *device);

#ifdef CONFIG_ANDROID_BINDERFS
bool is_binderfs_device(const struct inode *inode);
int __init init_binderfs(void);
struct dentry *binderfs_create_file(struct dentry *dir, const char *name,
				    const struct file_operations *fops,
				    void *data);
struct dentry *binderfs_create_dir(struct dentry *dir, const char *name);
void binderfs_remove_file(struct dentry *dentry);
struct dentry *binderfs_get_proc_log_dir(struct super_block *sb);
int binderfs_create_logs(struct dentry *root, struct dentry **proc_log_dir);
#else
static inline bool is_binderfs_device(const struct inode *inode)
{
	return false;
}
static inline struct dentry *binderfs_create_file(struct dentry *dir,
						  const char *name,
						  const struct file_operations *fops,
						  void *data)
{
	return ERR_PTR(-ENODEV);
}
static inline struct dentry *binderfs_get_proc_log_dir(struct super_block *sb)
{
	return NULL;
}
static inline int __init init_binderfs(void)
{
	return 0;
}
static inline void binderfs_remove_file(struct dentry *dentry) { }
#endif

#endif /* _LINUX_BINDER_INTERNAL_H */

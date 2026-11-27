# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2018-2020 Oplus. All rights reserved.
vendor := $(srctree)/$(src)

ifeq ($(PDEM30_BUILD),1)
# OPPO PDEM30 / Kona project 19066. The source snapshot contains this project only.
subdir-y += 19066
else
subdir-y += qcom
ifeq ($(strip $(BRAND_SHOW_FLAG)),oneplus)
# OnePlus SM8250 projects
subdir-y += 19821 19855 19811 19805 20809 20828 20801 20813
else ifeq ($(strip $(BRAND_SHOW_FLAG)),realme)
# realme SM8250 projects
subdir-y += 19795 19795_t0_evt2 20607 19705 19705_t0_evt2 21615 21619 oplus
else
# OPPO SM8250 / SM7250 / SM7225 projects
subdir-y += 19065 19066 19161 20135 20061 20161 20351
subdir-y += 19125 19101 19335 19191 19015 19517 oplus
endif
endif

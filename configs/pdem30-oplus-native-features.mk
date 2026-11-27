# Reconstructed from the Oplus native-feature set used by the verified PDEM30 #9 build.
# These are Make variables as well as C preprocessor feature flags; Kbuild sub-makes
# need the exported values to include the matching Oplus objects.
export OPLUS_FEATURE_UFSPLUS := yes
export OPLUS_FEATURE_UFS_SHOW_LATENCY := yes
export OPLUS_FEATURE_PADL_STATISTICS := yes
export OPLUS_FEATURE_PROCESS_RECLAIM := yes
export OPLUS_FEATURE_MEMLEAK_DETECT := yes
export OPLUS_FEATURE_WIFI_ROUTERBOOST := yes
export OPLUS_FEATURE_SECURE_GUARD := yes
export OPLUS_FEATURE_SECURE_ROOTGUARD := yes
export CONFIG_OPLUS_SECURE_GUARD := y
export CONFIG_OPLUS_ROOT_CHECK := y

AHX/HVL replayer from HivelyTracker by Pete Gordon and contributors, https://github.com/pete-gordon/hivelytracker
(Replayer_Windows), BSD 3-Clause, see LICENSE. Changed here: the tables in `hvl_tables.h` are declared `extern`, and the two
generated ones are defined in `hvl_tables.c`, so that it links without `-fcommon`.

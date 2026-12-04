.PHONY: lintcheck format cleansql docs clean test all

PLJS_VERSION = 1.1.0-dev

PG_CONFIG ?= pg_config
PGXS := $(shell $(PG_CONFIG) --pgxs)
INCLUDEDIR := ${shell $(PG_CONFIG) --includedir}
INCLUDEDIR_SERVER := ${shell $(PG_CONFIG) --includedir-server}


CP = cp
SRCS = src/pljs.c src/cache.c src/functions.c src/types.c src/params.c src/modules.c src/hooks.c src/semver.c
OBJS = src/pljs.o src/cache.o src/functions.o src/types.o src/params.o src/modules.o src/hooks.o src/semver.o
MODULE_big = pljs
EXTENSION = pljs

# The releases that can be upgraded from.  Every 1.0.x release has the same SQL
# objects, so one script (upgrade/from-1.0.x.sql) serves all of them.  The 1.0.5
# install script is kept so that an upgrade can be tested from a real 1.0.5.
UPGRADE_FROM = 1.0.0 1.0.1 1.0.3 1.0.4 1.0.5 1.0.6
UPGRADE_SQL = $(foreach v,$(UPGRADE_FROM),pljs--$(v)--$(PLJS_VERSION).sql)
EXTENSION_SQL = pljs--$(PLJS_VERSION).sql $(UPGRADE_SQL) pljs--1.0.5.sql
DATA = pljs.control $(EXTENSION_SQL)
PG_CFLAGS += -fPIC -Wall -Wextra -Wno-unused-parameter -Wno-declaration-after-statement \
    -Wno-cast-function-type -std=c11 -DPLJS_VERSION=\"$(PLJS_VERSION)\" -DEXPOSE_GC
SHLIB_LINK = -Ldeps/quickjs -lquickjs

ifeq ($(DEBUG), 1)
PG_CFLAGS += -g
SHLIB_LINK += -g
endif

ifeq ($(DEBUG_MEMORY), 1)
PG_CFLAGS += -fno-omit-frame-pointer -fsanitize=address
SHLIB_LINK += -fsanitize=address
endif

ifneq ($(DISABLE_DIRECT_JSONB_CONVERSION), 1)
PG_CFLAGS += -DJSONB_DIRECT_CONVERSION
endif

ifeq ($(EXPOSE_GC), 1)
PG_CFLAGS += -DEXPOSE_GC
endif

REGRESS = init-extension function json jsonb json_conv types bytea context \
	cursor array_spread plv8_regressions memory_limits inline composites \
	trigger procedure find_function start_proc window modules packages static_import regressions \
	pg_spi_freetuptable \
	pg_prepared_plan_lifetime \
	currentresource \
	pg_typedarray_views \
	pg_find_function_no_perm \
	pg_caught_error_stack \
	pg_cursor_error_recovery \
	pg_prepared_plan_gc \
	pg_memory_limit_set \
	pg_cancellation \
	pg_stack_depth \
	pg_param_plan_leak \
	pg_object_keys_leak \
	pg_errordata_stack \
	pg_return_next_null_row \
	pg_column_name_mismatch \
	pg_record_column_leak \
	pg_param_plan_error_leak \
	pg_cursor_plan_lifetime \
	pg_record_no_column_list \
	pg_return_next_error_frames \
	pg_error_envelope_fields \
	pg_validator \
	pg_cross_backend_invalidation \
	pg_find_function_refcount \
	pg_trigger_spi \
	pg_nested_stack_anchor \
	pg_composite_null_datum \
	pg_error_sqlstate \
	pg_error_sqlstate_reraise \
	pg_execute_resource_release \
	pg_plan_argcount_sqlstate \
	pg_targeted_invalidation \
	pg_jsonb_array_return \
	pg_array_shape \
	pg_single_column_row_object \
	pg_number_string_parse \
	pg_name_bind \
	pg_invalid_date \
	pg_integer_range \
	pg_bool_string_parse \
	pg_conversion_footguns \
	pg_return_null_fcinfo \
	pg_array_undefined_elements \
	pg_window_polymorphic_args \
	pg_plv8_report_cases \
	pg_fallback_type_io \
	pg_type_io_domains \
	pg_type_io_typmod \
	pg_null_result \
	pg_result_conversion_spi \
	pg_prepare_declared_types \
	pg_conversion_user_code \
	pg_prepare_memory_context \
	pg_error_extraction_spi \
	pg_call_storage \
	pg_setof_composite_domain \
	pg_return_next_domain_check \
	pg_plan_parameter_memory \
	pg_json_writer \
	pg_bytea_bytes \
	pg_fallback_scratch_memory \
	pg_fallback_round_trip \
	pg_builtin_conversion_errors \
	pg_argument_leak \
	pg_window_executor_error \
	pg_conversion_error_leaks \
	pg_array_length_range \
	pg_utf8_validation \
	pg_pseudotype_values \
	pg_setof_polymorphic_result \
	pg_conversion_exceptions \
	pg_bigint_conversions \
	pg_conversion_cancel \
	pg_conversion_retry \
	pg_cursor_count \
	pg_top_level_code \
	pg_argument_positions \
	pg_encoding_text \
	pg_resource_cleanup \
	pg_parallel_mode \
	pg_quickjs_symbols \
	pg_variadic_any \
	hooks \
	privileges \
	dump_restore \
	upgrade \
	language_handler \
	language_handler_limits \
	tle_modules

all: deps/quickjs/quickjs.h deps/quickjs/libquickjs.a $(EXTENSION_SQL)

include $(PGXS)

src/pljs.o: deps/quickjs/libquickjs.a

deps/quickjs/quickjs.h:
	mkdir -p deps
	git submodule update --init --recursive
	patch -p1 <patches/01-shared-lib-build
	patch -p1 <patches/02-unicode-conflict

deps/quickjs/libquickjs.a: deps/quickjs/quickjs.h
	cd deps/quickjs && make

format:
	clang-format -i $(SRCS) src/pljs.h src/semver.h

pljs--$(PLJS_VERSION).sql: pljs.sql
	$(CP) pljs.sql pljs--$(PLJS_VERSION).sql

$(UPGRADE_SQL): upgrade/from-1.0.x.sql
	$(CP) upgrade/from-1.0.x.sql $@

pljs--1.0.5.sql: upgrade/pljs-1.0.5.sql
	$(CP) upgrade/pljs-1.0.5.sql $@

lintcheck:
	clang-tidy $(SRCS) -- $(LINTFLAGS) -I$(INCLUDEDIR) -I$(INCLUDEDIR_SERVER) -I$(PWD) --std=c11

all: deps/quickjs/quickjs.h deps/quickjs/libquickjs.a $(EXTENSION_SQL)

clean: cleansql

cleansql:
	$(RM) -f $(EXTENSION_SQL)

docs:
	doxygen src/Doxyfile

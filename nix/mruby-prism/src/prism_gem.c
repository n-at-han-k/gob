/*
 * mruby-prism: the Prism AST, as Ruby objects, inside mruby.
 *
 * Prism is already linked into libmruby.a -- it is mruby's compiler from 4.1
 * -- so this gem adds no parser. It only hands the tree that pm_parse()
 * builds to Ruby.
 *
 * Two things shape the implementation:
 *
 *   - Prism's allocations here go through mrb_malloc(global_mrb, ...), set up
 *     by mruby-compiler/include/prism_xallocator.h. global_mrb has to hold a
 *     live mrb_state before any pm_* call.
 *
 *   - A node is a pointer into an arena, not an object with its own lifetime.
 *     The arena is freed in one piece by pm_arena_free(), so every Ruby Node
 *     keeps its Result alive through an instance variable, and the Result owns
 *     the arena, the parser and a copy of the source.
 */

#include <mruby.h>
#include <mruby/class.h>
#include <mruby/data.h>
#include <mruby/string.h>
#include <mruby/array.h>
#include <mruby/variable.h>

#include <prism.h>
#include <prism/serialize.h>
#include <prism/buffer.h>
#include <string.h>
#include <ctype.h>

extern mrb_state *global_mrb;

/* ------------------------------------------------------------------ Result */

typedef struct {
  pm_arena_t *arena;
  pm_parser_t *parser;
  pm_node_t *root;
  uint8_t *source;
  size_t length;
} mrb_prism_result;

static void
prism_result_free(mrb_state *mrb, void *ptr)
{
  mrb_prism_result *r = (mrb_prism_result *)ptr;
  if (r == NULL) return;
  /* Freeing the parser and the arena runs Prism's own deallocation, which
     reaches xfree() -> mrb_free(global_mrb, ...). Park the state again: a GC
     sweep can run at a point where another parse has moved it on. */
  mrb_state *saved = global_mrb;
  global_mrb = mrb;
  if (r->parser) pm_parser_free(r->parser);
  if (r->arena) pm_arena_free(r->arena);
  global_mrb = saved;
  if (r->source) mrb_free(mrb, r->source);
  mrb_free(mrb, r);
}

static const mrb_data_type prism_result_type = {
  "Prism::Result", prism_result_free
};

/* -------------------------------------------------------------------- Node */

typedef struct {
  const pm_node_t *node;
} mrb_prism_node;

/* The node itself lives in the arena, so nothing here is owned. */
static void
prism_node_free(mrb_state *mrb, void *ptr)
{
  if (ptr) mrb_free(mrb, ptr);
}

static const mrb_data_type prism_node_type = {
  "Prism::Node", prism_node_free
};

static struct RClass *node_class_cache = NULL;

/*
 * PM_CALL_NODE -> :call_node, so Ruby sees the names Prism's own Ruby API
 * uses rather than the C enum spelling.
 */
static mrb_value
node_type_sym(mrb_state *mrb, pm_node_type_t type)
{
  const char *name = pm_node_type(type);
  if (name == NULL) return mrb_symbol_value(mrb_intern_lit(mrb, "unknown"));

  if (strncmp(name, "PM_", 3) == 0) name += 3;

  char buf[128];
  size_t i = 0;
  for (; name[i] != '\0' && i < sizeof(buf) - 1; i++) {
    buf[i] = (char)tolower((unsigned char)name[i]);
  }
  buf[i] = '\0';
  return mrb_symbol_value(mrb_intern(mrb, buf, i));
}

static mrb_value
node_wrap(mrb_state *mrb, const pm_node_t *node, mrb_value result)
{
  if (node == NULL) return mrb_nil_value();

  mrb_prism_node *data = (mrb_prism_node *)mrb_malloc(mrb, sizeof(*data));
  data->node = node;

  mrb_value obj = mrb_obj_value(mrb_data_object_alloc(mrb, node_class_cache,
                                                      data, &prism_node_type));
  /* Keeps the arena that owns `node` reachable for as long as this object is. */
  mrb_iv_set(mrb, obj, mrb_intern_lit(mrb, "@result"), result);
  return obj;
}

static mrb_prism_node *
node_data(mrb_state *mrb, mrb_value self)
{
  return (mrb_prism_node *)mrb_data_get_ptr(mrb, self, &prism_node_type);
}

static mrb_value
node_result(mrb_state *mrb, mrb_value self)
{
  return mrb_iv_get(mrb, self, mrb_intern_lit(mrb, "@result"));
}

static mrb_prism_result *
result_data(mrb_state *mrb, mrb_value result)
{
  return (mrb_prism_result *)mrb_data_get_ptr(mrb, result, &prism_result_type);
}

/* ------------------------------------------------------- child collection */

typedef struct {
  mrb_state *mrb;
  mrb_value ary;
  mrb_value result;
} child_collector;

static pm_visit_result_t
collect_child(const pm_node_t *node, void *data)
{
  child_collector *c = (child_collector *)data;
  mrb_ary_push(c->mrb, c->ary, node_wrap(c->mrb, node, c->result));
  /* One level only: the caller asked for children, not descendants. */
  return PM_VISIT_SKIP;
}

static mrb_value
node_child_nodes(mrb_state *mrb, mrb_value self)
{
  mrb_prism_node *data = node_data(mrb, self);
  mrb_value ary = mrb_ary_new(mrb);

  child_collector c = { mrb, ary, node_result(mrb, self) };
  pm_visit_child_nodes(data->node, collect_child, &c);
  return ary;
}

/* ------------------------------------------------------------ Node methods */

static mrb_value
node_type_m(mrb_state *mrb, mrb_value self)
{
  return node_type_sym(mrb, node_data(mrb, self)->node->type);
}

static mrb_value
node_type_name(mrb_state *mrb, mrb_value self)
{
  const char *name = pm_node_type(node_data(mrb, self)->node->type);
  return name ? mrb_str_new_cstr(mrb, name) : mrb_nil_value();
}

static mrb_value
node_start_offset(mrb_state *mrb, mrb_value self)
{
  return mrb_fixnum_value((mrb_int)node_data(mrb, self)->node->location.start);
}

static mrb_value
node_length(mrb_state *mrb, mrb_value self)
{
  return mrb_fixnum_value((mrb_int)node_data(mrb, self)->node->location.length);
}

static mrb_value
node_slice(mrb_state *mrb, mrb_value self)
{
  mrb_prism_node *data = node_data(mrb, self);
  mrb_prism_result *r = result_data(mrb, node_result(mrb, self));

  uint32_t start = data->node->location.start;
  uint32_t len = data->node->location.length;
  if ((size_t)start + len > r->length) return mrb_nil_value();

  return mrb_str_new(mrb, (const char *)r->source + start, len);
}

static mrb_value
node_inspect(mrb_state *mrb, mrb_value self)
{
  mrb_prism_node *data = node_data(mrb, self);
  const char *name = pm_node_type(data->node->type);
  return mrb_format(mrb, "#<Prism::Node %s %d..%d>",
                    name ? name : "?",
                    (mrb_int)data->node->location.start,
                    (mrb_int)(data->node->location.start +
                              data->node->location.length));
}

/* ---------------------------------------------------------- Result methods */

static mrb_value
result_value(mrb_state *mrb, mrb_value self)
{
  mrb_prism_result *r = result_data(mrb, self);
  return node_wrap(mrb, r->root, self);
}

static mrb_value
result_source(mrb_state *mrb, mrb_value self)
{
  mrb_prism_result *r = result_data(mrb, self);
  return mrb_str_new(mrb, (const char *)r->source, r->length);
}

static mrb_value
result_error_count(mrb_state *mrb, mrb_value self)
{
  mrb_prism_result *r = result_data(mrb, self);
  return mrb_fixnum_value((mrb_int)pm_parser_errors_size(r->parser));
}

static mrb_value
result_success_p(mrb_state *mrb, mrb_value self)
{
  mrb_prism_result *r = result_data(mrb, self);
  return mrb_bool_value(pm_parser_errors_size(r->parser) == 0);
}

/*
 * Each error as "offset: message", which is enough to raise a useful
 * SyntaxError from Ruby without exposing pm_diagnostic_t.
 */
static mrb_value
result_errors(mrb_state *mrb, mrb_value self)
{
  mrb_prism_result *r = result_data(mrb, self);
  mrb_value ary = mrb_ary_new(mrb);

  size_t count = pm_parser_errors_size(r->parser);
  if (count == 0) return ary;

  const pm_diagnostic_t *d = pm_parser_errors_first(r->parser);
  for (size_t i = 0; i < count && d != NULL; i++) {
    pm_location_t loc = pm_diagnostic_location(d);
    const char *msg = pm_diagnostic_message(d);
    mrb_ary_push(mrb, ary,
                 mrb_format(mrb, "%d: %s", (mrb_int)loc.start,
                            msg ? msg : "(no message)"));
    d = pm_diagnostic_next(d);
  }
  return ary;
}

/* ------------------------------------------------------------- Prism.parse */

static mrb_value
prism_parse(mrb_state *mrb, mrb_value self)
{
  const char *src;
  mrb_int src_len;
  mrb_get_args(mrb, "s", &src, &src_len);

  struct RClass *prism = mrb_module_get(mrb, "Prism");
  struct RClass *result_class = mrb_class_get_under(mrb, prism, "Result");

  mrb_prism_result *r = (mrb_prism_result *)mrb_malloc(mrb, sizeof(*r));
  memset(r, 0, sizeof(*r));

  /* Prism holds the source by pointer for the life of the tree, and an mruby
     String can be moved or mutated underneath it, so take a copy this gem
     owns. One extra byte keeps a zero-length source off a NULL pointer. */
  r->length = (size_t)src_len;
  r->source = (uint8_t *)mrb_malloc(mrb, r->length + 1);
  if (r->length > 0) memcpy(r->source, src, r->length);
  r->source[r->length] = '\0';

  /* Hand the object over before parsing, so a raise from mrb_malloc inside
     Prism cannot leak the arena: the GC finalizer owns it from here. */
  mrb_value result = mrb_obj_value(mrb_data_object_alloc(mrb, result_class, r,
                                                         &prism_result_type));

  mrb_state *saved = global_mrb;
  global_mrb = mrb;
  r->arena = pm_arena_new();
  r->parser = pm_parser_new(r->arena, r->source, r->length, NULL);
  r->root = pm_parse(r->parser);
  global_mrb = saved;

  return result;
}

/* --------------------------------------------------------------- Prism.dump
 *
 * The serialized AST, in Prism's own wire format. This is what Prism's Ruby
 * library reads in Prism.load to build its typed node classes, so it is the
 * bridge to that whole API -- and from there to
 * Prism::Translation::Ripper.
 *
 * mruby-compiler compiles Prism with PRISM_BUILD_MINIMAL, which defines
 * PRISM_EXCLUDE_SERIALIZATION and drops pm_serialize entirely. The build
 * config sets MRC_DEBUG to keep it, so a build without that define will fail
 * to link this.
 */
static mrb_value
prism_dump(mrb_state *mrb, mrb_value self)
{
  const char *src;
  mrb_int src_len;
  mrb_get_args(mrb, "s", &src, &src_len);

  mrb_state *saved = global_mrb;
  global_mrb = mrb;

  pm_buffer_t *buffer = pm_buffer_new();
  if (buffer == NULL) {
    global_mrb = saved;
    mrb_raise(mrb, E_RUNTIME_ERROR, "pm_buffer_new failed");
  }

  pm_serialize_parse(buffer, (const uint8_t *)src, (size_t)src_len, NULL);

  mrb_value out = mrb_str_new(mrb, pm_buffer_value(buffer),
                              (mrb_int)pm_buffer_length(buffer));

  pm_buffer_free(buffer);
  global_mrb = saved;
  return out;
}

/* -------------------------------------------------------------------- init */

void
mrb_mruby_prism_gem_init(mrb_state *mrb)
{
  struct RClass *prism = mrb_define_module(mrb, "Prism");
  mrb_define_module_function(mrb, prism, "parse", prism_parse, MRB_ARGS_REQ(1));
  mrb_define_module_function(mrb, prism, "dump", prism_dump, MRB_ARGS_REQ(1));

  struct RClass *result = mrb_define_class_under(mrb, prism, "Result", mrb->object_class);
  MRB_SET_INSTANCE_TT(result, MRB_TT_CDATA);
  mrb_define_method(mrb, result, "value", result_value, MRB_ARGS_NONE());
  mrb_define_method(mrb, result, "source", result_source, MRB_ARGS_NONE());
  mrb_define_method(mrb, result, "success?", result_success_p, MRB_ARGS_NONE());
  mrb_define_method(mrb, result, "error_count", result_error_count, MRB_ARGS_NONE());
  mrb_define_method(mrb, result, "errors", result_errors, MRB_ARGS_NONE());

  struct RClass *node = mrb_define_class_under(mrb, prism, "Node", mrb->object_class);
  MRB_SET_INSTANCE_TT(node, MRB_TT_CDATA);
  node_class_cache = node;
  mrb_define_method(mrb, node, "type", node_type_m, MRB_ARGS_NONE());
  mrb_define_method(mrb, node, "type_name", node_type_name, MRB_ARGS_NONE());
  mrb_define_method(mrb, node, "start_offset", node_start_offset, MRB_ARGS_NONE());
  mrb_define_method(mrb, node, "length", node_length, MRB_ARGS_NONE());
  mrb_define_method(mrb, node, "slice", node_slice, MRB_ARGS_NONE());
  mrb_define_method(mrb, node, "child_nodes", node_child_nodes, MRB_ARGS_NONE());
  mrb_define_method(mrb, node, "inspect", node_inspect, MRB_ARGS_NONE());
}

void
mrb_mruby_prism_gem_final(mrb_state *mrb)
{
  (void)mrb;
}


/*
** dm_load_irep - run precompiled bytecode.
**
** dm_eval hands source to the compiler, which for a large program is most of
** the startup: Prism parses it and the codegen compiles it on every run. The
** bytecode mrbc emits carries none of that cost, so the transpiler ships as
** an .mrb and arrives here instead.
**
** RITE is read in place and the irep it yields outlives this call, so the
** buffer has to stay mapped for the life of the VM. The host leaks the guest
** allocation on purpose rather than freeing it on return.
**
** Guarded like every other entry point that runs Ruby: a raise inside the
** loaded program is captured, never unwound through a host frame.
*/
static mrb_value
body_load_irep(mrb_state *m, void *ud)
{
  dm_op *op = (dm_op*)ud;
  return mrb_load_irep_buf(m, op->ptr, (size_t)op->len);
}

int32_t
DM_EXPORT(dm_load_irep)(uint32_t buf, uint32_t len)
{
  dm_op op = {(const char*)(uintptr_t)buf, (mrb_int)len, mrb_nil_value(), 0, 0, 0};
  return protected_run(body_load_irep, &op);
}

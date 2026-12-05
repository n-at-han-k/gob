/*
** dm_load_irep - run precompiled bytecode.
**
** RITE is read in place and the irep it yields outlives this call.
** Buffer has to stay mapped.
** The host leaks the guest allocation on purpose rather than freeing it on return.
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

package mruby

func (vm *VM) LoadIrep(code []byte) (*Value, error) {
	defer vm.enter()()

	raw, err := vm.in.LoadIrep(code, true)
	if err != nil {
		return nil, vm.wrap(err)
	}
	return vm.capture(raw)
}

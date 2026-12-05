package mrubyvm

func (in *Instance) LoadIrep(code []byte, wantRef bool) (v Value, err error) {
	defer in.enter()()
	defer in.guard(&err)

	g, err := in.push(string(code))
	if err != nil {
		return Value{}, err
	}
	defer in.drop(g)
	if err := in.status(in.fn.loadIrep(g.ptr, g.len)); err != nil {
		return Value{}, err
	}
	return in.value(wantRef), nil
}

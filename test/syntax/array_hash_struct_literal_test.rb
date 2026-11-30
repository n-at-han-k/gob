# frozen_string_literal: true

require_relative "support/syntax_test"

class ArrayHashStructLiteralTest < SyntaxTest

  def test_nested_array
    go = transpile(<<~GOB)
      module Main
        var :x, Array[Array[int]]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x [][]int
    GO
  end

  def test_nested_hash_value
    go = transpile(<<~GOB)
      module Main
        var :x, Hash[string, Array[int]]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x map[string][]int
    GO
  end

  def test_nested_hash_hash
    go = transpile(<<~GOB)
      module Main
        var :x, Hash[string, Hash[string, int]]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x map[string]map[string]int
    GO
  end

  def test_array_of_hash
    go = transpile(<<~GOB)
      module Main
        var :x, Array[Hash[string, int]]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x []map[string]int
    GO
  end

  def test_hash_with_proc_value
    go = transpile(<<~GOB)
      module Main
        var :x, Hash[string, Proc[int, [bool]]]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x map[string]func(int) bool
    GO
  end

  def test_deeply_nested_hash_array
    go = transpile(<<~GOB)
      module Main
        var :x, Hash[string, Array[Hash[string, int]]]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x map[string][]map[string]int
    GO
  end

  def test_fixed_array_of_arrays
    go = transpile(<<~GOB)
      module Main
        var :x, Array[Array[int, 4], 8]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x [8][4]int
    GO
  end

  def test_empty_struct_type
    go = transpile(<<~GOB)
      module Main
        var :x, Struct[]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x struct{}
    GO
  end

  def test_empty_class_type_alias
    go = transpile(<<~GOB)
      module Main
        var :x, Class[]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x struct{}
    GO
  end

  def test_bare_struct_type
    go = transpile(<<~GOB)
      module Main
        var :x, Struct
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x struct{}
    GO
  end

  def test_class_new_array_of_struct
    go = transpile(<<~GOB)
      module Main
        var armFits = Class.new(Array[struct, 1])
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type armFits [1]struct{}
    GO
  end

  def test_hash_new_with_rocket_keys
    go = transpile(<<~GOB)
      module Main
        def main # ()
          m = Hash[string, int].new("a" => 1, "b" => 2)
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	m := map[string]int{"a": 1, "b": 2}
}
    GO
  end

  def test_hash_new_with_symbol_keys
    go = transpile(<<~GOB)
      module Main
        def main # ()
          m = Hash[string, int].new(a: 1, b: 2)
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	m := map[string]int{"a": 1, "b": 2}
}
    GO
  end

  def test_array_new_with_elements
    go = transpile(<<~GOB)
      module Main
        def main # ()
          xs = Array[int].new(1, 2, 3)
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	xs := []int{1, 2, 3}
}
    GO
  end

  def test_array_new_without_elements
    go = transpile(<<~GOB)
      module Main
        def main # ()
          xs = Array[string].new
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	xs := []string{}
}
    GO
  end

  def test_fixed_array_new_with_elements
    go = transpile(<<~GOB)
      module Main
        def main # ()
          xs = Array[int, 3].new(1, 2, 3)
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	xs := [3]int{1, 2, 3}
}
    GO
  end

  def test_nested_hash_of_array_new
    go = transpile(<<~GOB)
      module Main
        def main # ()
          m = Hash[string, Array[int]].new("a" => Array[int].new(1, 2))
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	m := map[string][]int{"a": []int{1, 2}}
}
    GO
  end

  def test_hash_new_as_call_argument
    go = transpile(<<~GOB)
      require "fmt"

      module Main
        def main # ()
          fmt.Println(Hash[string, string].new("charset" => "utf-8"))
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import "fmt"

func main() {
	fmt.Println(map[string]string{"charset": "utf-8"})
}
    GO
  end

  def test_array_new_as_call_argument
    go = transpile(<<~GOB)
      require "fmt"

      module Main
        def main # ()
          fmt.Println(Array[int].new(1, 2, 3))
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import "fmt"

func main() {
	fmt.Println([]int{1, 2, 3})
}
    GO
  end

  def test_literal_hash
    go = transpile(<<~GOB)
      module Main
        def main # ()
          m = { a: 1, b: 2 }
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	m := map[string]any{"a": 1, "b": 2}
}
    GO
  end

  def test_literal_hash_with_rocket_keys
    go = transpile(<<~GOB)
      module Main
        def main # ()
          m = { "a" => 1 }
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	m := map[string]any{"a": 1}
}
    GO
  end

  def test_named_arguments_at_call_site
    go = transpile(<<~GOB)
      module Main
        def update(fields) # (map[string]any)
        end

        def main # ()
          update(dirty: 1, sync_error: "x")
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func update(fields map[string]any) {
}

func main() {
	update(map[string]any{"dirty": 1, "sync_error": "x"})
}
    GO
  end

  def test_named_arguments_on_method_call
    go = transpile(<<~GOB)
      module Main
        class Row
          attr_accessor :path, string

          def Update(fields) # (map[string]any) -> error
            return nil
          end
        end

        def main # ()
          r = @Row.new(path: "a")
          _ = r.Update(dirty: 1)
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Row struct {
	path string
}

func (self *Row) Update(fields map[string]any) error {
	return nil
}

func main() {
	r := &Row{path: "a"}
	_ = r.Update(map[string]any{"dirty": 1})
}
    GO
  end

  def test_nameless_struct_literal_as_call_argument
    go = transpile(<<~GOB)
      require "os"
      require "text/template"

      module Main
        def main # ()
          t2 = template.Must(template.New("t2").Parse("Name: {{.Name}}\\n"))
          t2.Execute(os.Stdout, Struct[Name: string].new("Jane Doe"))
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import (
	"os"
	"text/template"
)

func main() {
	t2 := template.Must(template.New("t2").Parse("Name: {{.Name}}\n"))
	t2.Execute(os.Stdout, struct {
		Name string
	}{"Jane Doe"})
}
    GO
  end

  def test_nameless_struct_type_in_var_declaration
    go = transpile(<<~GOB)
      module Main
        var :x, Struct[Name: string, Age: int]
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

var x struct {
	Name string
	Age  int
}
    GO
  end

  def test_array_of_nameless_struct_literal
    go = transpile(<<~GOB)
      module Main
        def main # ()
          tests = Array[Struct[in: string, want: string]].new(
            Struct[in: string, want: string].new("a", "b"),
            Struct[in: string, want: string].new("c", "d")
          )
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	tests := []struct {
		in   string
		want string
	}{
		struct {
			in   string
			want string
		}{"a", "b"},
		struct {
			in   string
			want string
		}{"c", "d"},
	}
}
    GO
  end

  def test_nameless_struct_literal_with_named_fields
    go = transpile(<<~GOB)
      module Main
        def main # ()
          p = Struct[Name: string, Age: int].new(Name: "Ann", Age: 40)
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	p := struct {
		Name string
		Age  int
	}{Name: "Ann", Age: 40}
}
    GO
  end
end

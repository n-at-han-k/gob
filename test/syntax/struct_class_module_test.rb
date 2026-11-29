# frozen_string_literal: true

require_relative "support/syntax_test"

class StructClassModuleTest < SyntaxTest
  def test_struct_new_with_tags
    go = transpile(<<~GOB)
      module Main
        var Person = Struct.new(Name: string, Age: int)
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Person struct {
	Name string
	Age  int
}
    GO
  end

  def test_class_field_tags
    go = transpile(<<~GOB)
      module Main
        class Person
          attr_accessor :Name, string # `json:"name"`
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Person struct {
	Name string `json:"name"`
}
    GO
  end

  def test_struct_new_field_tags
    go = transpile(<<~GOB)
      module Main
        var Person = Struct.new(
          Name: string, # `json:"name"`
        )
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Person struct {
	Name string `json:"name"`
}
    GO
  end

  def test_module_as_interface
    go = transpile(<<~GOB)
      module Main
        module Greeter
          def Greet # (string) -> string
          end
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Greeter interface {
	Greet(string) string
}
    GO
  end

  def test_module_as_interface_multiple_methods
    go = transpile(<<~GOB)
      module Main
        module Vfs
          def Exists(filePath) # (string) -> bool
          end

          def Stat(filePath) # (string) -> (FileStat, error)
          end
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Vfs interface {
	Exists(filePath string) bool
	Stat(filePath string) (FileStat, error)
}
    GO
  end

  def test_class_include_module
    go = transpile(<<~GOB)
      module Main
        module Greeter
          def Greet # (string) -> string
          end
        end

        class Hello
          include Greeter

          def Greet(name) # (string) -> string
            return name
          end
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Greeter interface {
	Greet(string) string
}

type Hello struct {
	Greeter
}

func (self *Hello) Greet(name string) string {
	return name
}
    GO
  end

  def test_class_include_multiple_modules
    go = transpile(<<~GOB)
      module Main
        module Greeter
          def Greet # (string) -> string
          end
        end

        module Named
          def Name # () -> string
          end
        end

        class Hello
          include Greeter
          include Named

          def Greet(name) # (string) -> string
            return name
          end

          def Name # () -> string
            return "hello"
          end
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Greeter interface {
	Greet(string) string
}

type Named interface {
	Name() string
}

type Hello struct {
	Greeter
	Named
}

func (self *Hello) Greet(name string) string {
	return name
}

func (self *Hello) Name() string {
	return "hello"
}
    GO
  end

  def test_class_embeds_type_with_attr_accessor
    go = transpile(<<~GOB)
      module Vfs
        class Node
          attr_accessor fs.Inode
          attr_accessor :Root, string
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package vfs

import ()

type Node struct {
	fs.Inode
	Root string
}
    GO
  end

  def test_struct_new_embeds_positional_type
    go = transpile(<<~GOB)
      module Main
        var container = Struct.new(base, str: string)
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type container struct {
	base
	str string
}
    GO
  end

  def test_class_include_embeds_interface
    go = transpile(<<~GOB)
      module Main
        module Greeter
          def Greet # (string) -> string
          end
        end

        class Hello
          include Greeter
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Greeter interface {
	Greet(string) string
}

type Hello struct {
	Greeter
}
    GO
  end

  def test_class_include_embeds_interface_before_attr_accessor_fields
    go = transpile(<<~GOB)
      module Main
        module Greeter
          def Greet # (string) -> string
          end
        end

        class Hello
          include Greeter

          attr_accessor :Name, string
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Greeter interface {
	Greet(string) string
}

type Hello struct {
	Greeter
	Name string
}
    GO
  end

  def test_class_include_embeds_each_of_multiple_interfaces
    go = transpile(<<~GOB)
      module Main
        module Greeter
          def Greet # (string) -> string
          end
        end

        module Named
          def Name # () -> string
          end
        end

        class Hello
          include Greeter
          include Named
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Greeter interface {
	Greet(string) string
}

type Named interface {
	Name() string
}

type Hello struct {
	Greeter
	Named
}
    GO
  end

  def test_class_include_promotes_interface_into_struct_literal_field
    go = transpile(<<~GOB)
      module Main
        module Greeter
          def Greet # (string) -> string
          end
        end

        class Hello
          include Greeter

          attr_accessor :Name, string
        end

        def build(g) # (Greeter) -> Hello
          return Hello.new(Greeter: g, Name: "hi")
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type Greeter interface {
	Greet(string) string
}

type Hello struct {
	Greeter
	Name string
}

func build(g Greeter) Hello {
	return Hello{Greeter: g, Name: "hi"}
}
    GO
  end

  def test_class_inherits_primitive_type
    go = transpile(<<~GOB)
      module Directory
        class Path < string
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package directory

import ()

type Path string
    GO
  end

  def test_class_inherits_primitive_type_with_value_receiver_method
    go = transpile(<<~GOB)
      module Directory
        class Path < string
          protected def Exists # () -> bool
            return string(self) != ""
          end
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package directory

import ()

type Path string

func (self Path) Exists() bool {
	return string(self) != ""
}
    GO
  end

  def test_class_inherits_primitive_type_with_pointer_receiver_method
    go = transpile(<<~GOB)
      module Directory
        class Path < string
          def Clear # ()
            self = Path("")
          end
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package directory

import ()

type Path string

func (self *Path) Clear() {
	self = Path("")
}
    GO
  end

  def test_class_inherits_composite_type
    go = transpile(<<~GOB)
      module Main
        class CompressedSet < Array[byte]
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

type CompressedSet []byte
    GO
  end

  def test_class_inherits_class_embeds_parent
    go = transpile(<<~GOB)
      module Journal
        class Table
          attr_accessor :name, string
        end

        class FilesTable < Table
          attr_accessor :extra, int
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package journal

import ()

type Table struct {
	name string
}

type FilesTable struct {
	Table
	extra int
}
    GO
  end

  def test_class_inherits_class_embeds_parent_before_attr_accessor_fields
    go = transpile(<<~GOB)
      module Journal
        class Table
          attr_accessor :name, string
        end

        class FilesTable < Table
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package journal

import ()

type Table struct {
	name string
}

type FilesTable struct {
	Table
}
    GO
  end

  def test_class_inherits_class_promotes_parent_into_struct_literal
    go = transpile(<<~GOB)
      module Journal
        class Table
          attr_accessor :name, string
        end

        class FilesTable < Table
          attr_accessor :extra, int
        end

        def build(t) # (Table) -> FilesTable
          return FilesTable.new(Table: t, extra: 1)
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package journal

import ()

type Table struct {
	name string
}

type FilesTable struct {
	Table
	extra int
}

func build(t Table) FilesTable {
	return FilesTable{Table: t, extra: 1}
}
    GO
  end

  def test_class_inherits_class_overrides_parent_method
    go = transpile(<<~GOB)
      module Journal
        class Table
          attr_accessor :name, string

          def Create # () -> error
            return nil
          end
        end

        class FilesTable < Table
          def Create # () -> error
            if (err = self.Table.Create())
              return err
            end

            return nil
          end
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package journal

import ()

type Table struct {
	name string
}

func (self *Table) Create() error {
	return nil
}

type FilesTable struct {
	Table
}

func (self *FilesTable) Create() error {
	if err := self.Table.Create(); err != nil {
		return err
	}
	return nil
}
    GO
  end

  def test_class_inherits_qualified_type
    go = transpile(<<~GOB)
      module Vfs
        class Node < fs.Inode
          attr_accessor :Root, string
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package vfs

import ()

type Node struct {
	fs.Inode
	Root string
}
    GO
  end
end

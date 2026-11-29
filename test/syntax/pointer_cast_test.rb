# frozen_string_literal: true

require_relative "support/syntax_test"

class PointerCastTest < SyntaxTest

  def test_pointer_cast_simple
    go = transpile(<<~GOB)
      module Main
        def f(p) # (unsafe.Pointer)
          x = @@byte.(p)
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      func f(p unsafe.Pointer) {
      	x := (*byte)(p)
      }
    GO
  end

  def test_pointer_cast_qualified_type
    go = transpile(<<~GOB)
      require "unsafe"
      require "example.com/pkg/foo", foo

      module Main
        def f(p) # (unsafe.Pointer)
          x = @@foo.Bar.(p)
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      	"unsafe"
      	foo "example.com/pkg/foo"
      )

      func f(p unsafe.Pointer) {
      	x := (*foo.Bar)(p)
      }
    GO
  end

  def test_pointer_cast_nil
    go = transpile(<<~GOB)
      module Main
        class C; end
        var :_, C, @@C.(nil)
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      type C struct {}

      var _ C = (*C)(nil)
    GO
  end

  def test_pointer_cast_unsafe_pointer
    go = transpile(<<~GOB)
      require "unsafe"

      module Main
        def f(p) # (*int) -> unsafe.Pointer
          return unsafe.Pointer(p)
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import "unsafe"

      func f(p *int) unsafe.Pointer {
      	return unsafe.Pointer(p)
      }
    GO
  end
end

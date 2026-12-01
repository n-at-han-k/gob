# frozen_string_literal: true

require_relative "support/syntax_test"

class BitwiseTest < SyntaxTest

  def test_bitwise_and
    go = transpile(<<~GOB)
      module Main
        def f(a, b) # (int, int) -> int
          return a & b
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func f(a int, b int) int {
	return a & b
}
    GO
  end

  def test_bitwise_or
    go = transpile(<<~GOB)
      module Main
        def f(a, b) # (int, int) -> int
          return a | b
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func f(a int, b int) int {
	return a | b
}
    GO
  end

  def test_bitwise_xor
    go = transpile(<<~GOB)
      module Main
        def f(a, b) # (int, int) -> int
          return a ^ b
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func f(a int, b int) int {
	return a ^ b
}
    GO
  end

  def test_bitwise_left_shift
    go = transpile(<<~GOB)
      module Main
        def f(a, b) # (int, uint) -> int
          return a << b
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func f(a int, b uint) int {
	return a << b
}
    GO
  end

  def test_bitwise_right_shift
    go = transpile(<<~GOB)
      module Main
        def f(a, b) # (int, uint) -> int
          return a >> b
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func f(a int, b uint) int {
	return a >> b
}
    GO
  end

  def test_bitwise_not
    go = transpile(<<~GOB)
      module Main
        def f(x) # (int) -> int
          return ~x
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func f(x int) int {
	return ^x
}
    GO
  end

  def test_bit_clear
    go = transpile(<<~GOB)
      module Main
        def f(a, b) # (int, int) -> int
          return a &! b
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func f(a int, b int) int {
	return a &^ b
}
    GO
  end

  def test_bitwise_and_not_with_tilde
    go = transpile(<<~GOB)
      module Main
        def f(a, b) # (int, int) -> int
          return a & ~b
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func f(a int, b int) int {
	return a & ^b
}
    GO
  end

  def test_complex_bitwise_mask
    go = transpile(<<~GOB)
      require "syscall"

      module Main
        def f(p, flags) # (string, int)
          syscall.Open(p, int(flags) & ~(syscall.O_APPEND | gofuse.FMODE_EXEC), 0)
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import "syscall"

func f(p string, flags int) {
	syscall.Open(p, int(flags) & ^(syscall.O_APPEND|gofuse.FMODE_EXEC), 0)
}
    GO
  end

end

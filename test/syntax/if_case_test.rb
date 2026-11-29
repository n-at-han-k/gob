# frozen_string_literal: true

require_relative "support/syntax_test"

class IfCaseTest < SyntaxTest

  def test_if_err_magic
    go = transpile(<<~GOB)
      module Main
        def f(err) # (error) -> bool
          if err
            return true
          end
          return false
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      func f(err error) bool {
      	if err != nil {
      		return true
      	}
      	return false
      }
    GO
  end

  def test_unless_err_magic
    go = transpile(<<~GOB)
      module Main
        def f(err) # (error) -> bool
          unless err
            return true
          end
          return false
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      func f(err error) bool {
      	if err == nil {
      		return true
      	}
      	return false
      }
    GO
  end

  def test_if_assign_guard
    go = transpile(<<~GOB)
      module Main
        def f(m) # (Hash[string, int]) -> int
          if v = m["k"]
            return v
          end
          return 0
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      func f(m Hash[string, int]) int {
      	if v := m["k"]; v {
      		return v
      	}
      	return 0
      }
    GO
  end

  def test_if_assign_and_guard
    go = transpile(<<~GOB)
      module Main
        def f(m) # (Hash[string, int]) -> int
          if v = m["k"] && v > 0
            return v
          end
          return 0
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      func f(m Hash[string, int]) int {
      	if v := m["k"]; v > 0 {
      		return v
      	}
      	return 0
      }
    GO
  end

  def test_if_massign_guard
    go = transpile(<<~GOB)
      module Main
        def f(m) # (Hash[string, int]) -> int
          if (v, ok = m["k"])
            return v
          end
          return 0
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      func f(m Hash[string, int]) int {
      	if v, ok := m["k"]; ok {
      		return v
      	}
      	return 0
      }
    GO
  end

  def test_if_elsif_else
    go = transpile(<<~GOB)
      module Main
        def f(x) # (int) -> string
          if x > 0
            return "pos"
          elsif x < 0
            return "neg"
          else
            return "zero"
          end
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      func f(x int) string {
      	if x > 0 {
      		return "pos"
      	} else if x < 0 {
      		return "neg"
      	} else {
      		return "zero"
      	}
      }
    GO
  end

  def test_case_value_switch
    go = transpile(<<~GOB)
      module Main
        def f(x) # (int) -> string
          case x
          when 1
            return "one"
          when 2
            return "two"
          else
            return "other"
          end
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      func f(x int) string {
      	switch x {
      				case 1:
      			return "one"
      				case 2:
      			return "two"
      				default:
      			return "other"
      	}
      }
    GO
  end

  def test_case_type_switch
    go = transpile(<<~GOB)
      module Main
        def f(x) # (any) -> string
          case v = x.(type)
          when string
            return v
          when int
            return "int"
          else
            return "other"
          end
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      func f(x any) string {
      	switch v := x.(type) {
      				case string:
      			return v
      				case int:
      			return "int"
      				default:
      			return "other"
      	}
      }
    GO
  end

  def test_case_select_no_subject
    go = transpile(<<~GOB)
      require "fmt"

      module Main
        def f(ch) # (Chan[string])
          case
          when msg = ch.<<
            fmt.Println(msg)
          else
            fmt.Println("none")
          end
        end
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import "fmt"

      func f(ch Chan[string]) {
      	select {
      				case msg := <-ch:
      			fmt.Println(msg)
      				default:
      			fmt.Println("none")
      	}
      }
    GO
  end
end

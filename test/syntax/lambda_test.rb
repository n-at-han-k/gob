# frozen_string_literal: true

require_relative "support/syntax_test"

class LambdaTest < SyntaxTest

  # A lambda is a Go function literal, and its signature comment carries the
  # types Ruby cannot.
  # ---
  def test_lambda_no_params
    go = transpile(<<~GOB)
      module Main
        def main
          f = lambda {
            fmt.Println("hi")
          }
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	f := func() {
		fmt.Println("hi")
	}
}
    GO
  end

  # A signature comment carries the result type on its own. An empty
  # parameter list is not what makes the lambda a function of no arguments,
  # so `lambda { # () -> error` is the same signature as
  # `lambda { || # () -> error` and both emit `func() error`.
  # ---
  def test_lambda_no_params_result_without_pipes
    go = transpile(<<~GOB)
      module Main
        def main
          save = lambda { # () -> error
            return nil
          }
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	save := func() error {
		return nil
	}
}
    GO
  end

  # Dropping the result in argument position is the silent case: the lambda
  # becomes a `func()`, and the mismatch surfaces at the callee as
  # "cannot use func() {…} as func() error value".
  # ---
  def test_lambda_no_params_result_without_pipes_as_argument
    go = transpile(<<~GOB)
      module Main
        def main
          journal.Do(lambda { # () -> error
            return nil
          })
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	journal.Do(func() error {
		return nil
	})
}
    GO
  end

  def test_lambda_params_from_signature
    go = transpile(<<~GOB)
      module Main
        def main
          double = lambda { |value| # (int) -> int
            return value * 2
          }
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	double := func(value int) int {
		return value * 2
	}
}
    GO
  end

  def test_lambda_two_params
    go = transpile(<<~GOB)
      module Main
        def main
          cmp = lambda { |a, b| # (string, string) -> int
            return 0
          }
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	cmp := func(a string, b string) int {
		return 0
	}
}
    GO
  end

  def test_lambda_multiple_results
    go = transpile(<<~GOB)
      module Main
        def main
          parse = lambda { |text| # (string) -> (int, error)
            return 0, nil
          }
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	parse := func(text string) (int, error) {
		return 0, nil
	}
}
    GO
  end

  def test_lambda_no_params_with_result
    go = transpile(<<~GOB)
      module Main
        def counter # -> func() int
          return lambda { || # () -> int
            return 1
          }
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func counter() func() int {
	return func() int {
		return 1
	}
}
    GO
  end

  def test_lambda_as_argument
    go = transpile(<<~GOB)
      module Main
        def main
          slices.SortFunc(people, lambda { |a, b| # (person, person) -> int
            return 0
          })
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	slices.SortFunc(people, func(a person, b person) int {
		return 0
	})
}
    GO
  end

  # A goroutine takes a call, and a lambda is only needed when the goroutine
  # body is more than one.
  # ---
  def test_go_call
    go = transpile(<<~GOB)
      module Main
        def main
          go syncer.Run(ctx)
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	go syncer.Run(ctx)
}
    GO
  end

  def test_go_lambda
    go = transpile(<<~GOB)
      module Main
        def main
          go lambda {
            fmt.Println("one")
            fmt.Println("two")
          }.()
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	go func() {
		fmt.Println("one")
		fmt.Println("two")
	}()
}
    GO
  end

  def test_lambda_in_goroutine_is_not_wrapped_twice
    go = transpile(<<~GOB)
      module Main
        def main
          go openvfs.ServeAPI(ctx, socketPath, lambda { |event| # (directory.Event)
            fmt.Println(event)
          })
        end
      end
    GOB
    assert_equal(<<-'GO', go)
package main

import ()

func main() {
	go openvfs.ServeAPI(ctx, socketPath, func(event directory.Event) {
		fmt.Println(event)
	})
}
    GO
  end
end

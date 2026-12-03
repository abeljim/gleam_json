//// Encoders whose callbacks perform effects. Decoders come from
//// `gleam/dynamic/decode` and must be total.

import gleam/dict
import gleam/json
import gleam/list
import gleam/option.{None, Some}

pub effect Log {
  log(message: String) -> Nil
}

pub effect Raise {
  raise(message: String) -> a
}

fn collect_logs(
  action: fn() -> a uses {Log, ..e},
) -> #(a, List(String)) uses e {
  let run = handle action() {
    log(message, resume) -> fn(logged) { resume(Nil)([message, ..logged]) }
    value -> fn(logged) { #(value, list.reverse(logged)) }
  }
  run([])
}

fn catch(action: fn() -> a uses {Raise, ..e}) -> Result(a, String) uses e {
  handle action() {
    raise(message, _resume) -> Error(message)
    value -> Ok(value)
  }
}

pub fn array_test() {
  let #(encoded, messages) =
    collect_logs(fn() {
      json.array([1, 2], fn(x) {
        log("encoding")
        json.int(x)
      })
    })
  assert json.to_string(encoded) == "[1,2]"
  assert messages == ["encoding", "encoding"]
}

pub fn nullable_test() {
  let #(encoded, messages) =
    collect_logs(fn() {
      json.nullable(Some("hi"), fn(text) {
        log(text)
        json.string(text)
      })
    })
  assert json.to_string(encoded) == "\"hi\""
  assert messages == ["hi"]
  assert json.to_string(json.nullable(None, json.string)) == "null"
}

pub fn dict_aborts_test() {
  assert catch(fn() {
      json.dict(dict.from_list([#("a", 1)]), fn(key) { key }, fn(value) {
        case value {
          1 -> raise("cannot encode 1")
          _ -> json.int(value)
        }
      })
      |> json.to_string
    })
    == Error("cannot encode 1")
}

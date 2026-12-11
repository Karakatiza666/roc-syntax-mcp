# Bare source for `roc_check`: the scaffold adds the header and every module, and a
# default `view`. The UI belongs in a .boink template; the Roc a caller checks here is the
# model and the logic its handlers and holes call.
Item : { id : U64, name : Str, done : Bool }

Model : { items : List(Item), draft : Str, next_id : U64 }

init! : Str, Ctx(Model) => Model
init! = |_args, _ctx| { items: [], draft: "", next_id: 1 }

add : Model -> Model
add = |m|
	if m.draft.is_empty() {
		m
	} else {
		{ ..m, items: m.items.append({ id: m.next_id, name: m.draft, done: Bool.False }), draft: "", next_id: m.next_id + 1 }
	}

open_count : List(Item) -> U64
open_count = |items| items.count_if(|i| !i.done)

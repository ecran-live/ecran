package box

import (
	"errors"

	"ecran.live/server/internal/adapters/box/qjs"
)

// interpreter is QuickJS-NG, called into. Text goes in by being written into
// its memory and comes out by being read from it: it has no function of the
// child's to call, and the child evaluates nothing it was not handed as the
// file.
//
// Every call here can end in a panic: the made code panics when it is told to
// end (the child's clock) and when the interpreter's own code breaks. Neither
// is recovered here.
type interpreter struct {
	module  *qjs.Module
	runtime int32
	context int32
}

// said is what the file threw, as text.
type said struct{ text string }

func (s *said) Error() string { return "the file threw" }

// errFull is the box's memory with no room left for what it was handed.
var errFull = errors.New("no memory is left in the box")

// thrown is how the interpreter marks a value that stands for an exception:
// the tag in its upper half.
const thrown = 6

func isThrown(value int64) bool { return int32(value>>32) == thrown }

// newInterpreter is an interpreter with the language's own objects and
// nothing else: no module loader is set, and the two modules of the
// release that reach a system (std, os) are never loaded.
func newInterpreter() *interpreter {
	i := &interpreter{module: qjs.New(&refusals{})}
	i.module.X_initialize()
	i.runtime = i.module.XJS_NewRuntime()
	i.context = i.module.XJS_NewContext(i.runtime)
	return i
}

// put writes bytes into the box's memory, a zero after them, and says where
// they are. It answers false when the box has no room.
func (i *interpreter) put(bytes []byte) (int32, bool) {
	at := i.module.Xmalloc(int32(len(bytes) + 1))
	if at == 0 {
		return 0, false
	}
	memory := *i.module.Slice()
	copy(memory[at:], bytes)
	memory[int(at)+len(bytes)] = 0
	return at, true
}

// text is a value said as text, at most so many bytes of it, and how long
// it is whole. A value that cannot be said is the empty text.
func (i *interpreter) text(value int64, most int) (string, int) {
	lengthAt := i.module.Xmalloc(4)
	if lengthAt == 0 {
		return "", 0
	}
	defer i.module.Xfree(lengthAt)
	at := i.module.XJS_ToCStringLen2(i.context, lengthAt, value, 0)
	if at == 0 {
		// Saying it threw: what was thrown is taken off, and not said.
		i.module.XJS_FreeValue(i.context, i.module.XJS_GetException(i.context))
		return "", 0
	}
	defer i.module.XJS_FreeCString(i.context, at)
	memory := *i.module.Slice()
	length := int(uint32(memory[lengthAt]) | uint32(memory[lengthAt+1])<<8 | uint32(memory[lengthAt+2])<<16 | uint32(memory[lengthAt+3])<<24)
	return string(memory[int(at) : int(at)+min(length, most)]), length
}

// failure takes what was thrown off the interpreter and says it: its text,
// and under it where it was thrown, when it is an error that knows.
func (i *interpreter) failure() *said {
	value := i.module.XJS_GetException(i.context)
	defer i.module.XJS_FreeValue(i.context, value)
	text, _ := i.text(value, saidMost)
	if i.module.XJS_IsError(value) != 0 {
		if name, ok := i.put([]byte("stack")); ok {
			stack := i.module.XJS_GetPropertyStr(i.context, value, name)
			i.module.Xfree(name)
			if isThrown(stack) {
				i.module.XJS_FreeValue(i.context, i.module.XJS_GetException(i.context))
			} else {
				where, _ := i.text(stack, saidMost)
				i.module.XJS_FreeValue(i.context, stack)
				text += "\n" + where
			}
		}
	}
	if text == "" {
		text = "it threw something that cannot be said as text"
	}
	return &said{text}
}

// evaluate runs text as a script of its own. Where a most is given it says
// the script's value as text, at most so many bytes of it, with its whole
// length. The name is where an error says it was thrown.
func (i *interpreter) evaluate(code []byte, name string, most int) (string, int, error) {
	at, ok := i.put(code)
	if !ok {
		return "", 0, errFull
	}
	defer i.module.Xfree(at)
	nameAt, ok := i.put([]byte(name))
	if !ok {
		return "", 0, errFull
	}
	defer i.module.Xfree(nameAt)
	value := i.module.XJS_Eval(i.context, at, int32(len(code)), nameAt, 0)
	if isThrown(value) {
		return "", 0, i.failure()
	}
	defer i.module.XJS_FreeValue(i.context, value)
	if most == 0 {
		// Not asked for: saying a value can run the file's own code.
		return "", 0, nil
	}
	text, length := i.text(value, most)
	return text, length, nil
}

// How the interpreter is told to read a text: as a module, and without
// running it. The numbers are QuickJS's own (JS_EVAL_TYPE_MODULE,
// JS_EVAL_FLAG_COMPILE_ONLY).
const (
	asAModule  = 1 << 0
	notToBeRun = 1 << 5
)

// read reads text as a module of a name, and runs none of it: what the text
// imports is looked for, and with no loader set nothing is found but a module
// read here before. The module is then there to be asked for by its name.
func (i *interpreter) read(code []byte, name string) error {
	at, ok := i.put(code)
	if !ok {
		return errFull
	}
	defer i.module.Xfree(at)
	nameAt, ok := i.put([]byte(name))
	if !ok {
		return errFull
	}
	defer i.module.Xfree(nameAt)
	value := i.module.XJS_Eval(i.context, at, int32(len(code)), nameAt, asAModule|notToBeRun)
	if isThrown(value) {
		return i.failure()
	}
	// The interpreter keeps the module by its name: this is one hold on it
	// given back.
	i.module.XJS_FreeValue(i.context, value)
	return nil
}

// settle runs what the interpreter has waiting (a promise's next step) until
// nothing waits.
func (i *interpreter) settle() error {
	for {
		switch ran := i.module.XJS_ExecutePendingJob(i.runtime, 0); {
		case ran == 0:
			return nil
		case ran < 0:
			return i.failure()
		}
	}
}

// hand writes bytes into the box's memory and names them as a text among the
// file's own. They are never read as code.
func (i *interpreter) hand(name string, bytes []byte) error {
	at, ok := i.put(bytes)
	if !ok {
		return errFull
	}
	defer i.module.Xfree(at)
	nameAt, ok := i.put([]byte(name))
	if !ok {
		return errFull
	}
	defer i.module.Xfree(nameAt)
	value := i.module.XJS_NewStringLen(i.context, at, int32(len(bytes)))
	if isThrown(value) {
		i.module.XJS_FreeValue(i.context, i.module.XJS_GetException(i.context))
		return errFull
	}
	global := i.module.XJS_GetGlobalObject(i.context)
	defer i.module.XJS_FreeValue(i.context, global)
	// The property takes the value over, whether it is set or not.
	if i.module.XJS_SetPropertyStr(i.context, global, nameAt, value) < 0 {
		i.module.XJS_FreeValue(i.context, i.module.XJS_GetException(i.context))
		return errFull
	}
	return nil
}

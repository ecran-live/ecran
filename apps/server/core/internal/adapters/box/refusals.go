package box

import (
	"fmt"
	"time"

	"ecran.live/server/internal/adapters/box/qjs"
	"ecran.live/server/internal/domain"
)

// refusals is everything the interpreter can ask of the system it runs on:
// the 21 functions its module imports, and no other. It is told the time and
// that there is no environment. Everything of files, every one by its
// descriptor and every one by its path, is answered "there is no such thing".
// No function of a network is among the 21.
type refusals struct {
	module *qjs.Module
}

// The two answers of a refusal, as the module's C library names them.
const (
	noSuchDescriptor int32 = 8  // EBADF
	noSuchFunction   int32 = 52 // ENOSYS
)

// Init is told the module once it is made. The box's memory is given all it
// may ever have here, so that it grows in place: grown a piece at a time, each
// growth is a copy, and a box filled to its most costs its process four times
// that.
func (r *refusals) Init(module any) {
	r.module = module.(*qjs.Module)
	memory := r.module.Slice()
	whole := make([]byte, len(*memory), domain.BoxMemory)
	copy(whole, *memory)
	*memory = whole
}

// put32 writes a number into the box's memory, where the module asked for it.
func (r *refusals) put32(at int32, value uint32) {
	memory := *r.module.Slice()
	memory[at], memory[at+1], memory[at+2], memory[at+3] = byte(value), byte(value>>8), byte(value>>16), byte(value>>24)
}

// The time. A file may know it: it is told the day anyway.
func (r *refusals) Xclock_time_get(clock int32, precision int64, at int32) int32 {
	now := uint64(time.Now().UnixNano())
	r.put32(at, uint32(now))
	r.put32(at+4, uint32(now>>32))
	return 0
}

// The environment: there is none, and its size is nothing.
func (r *refusals) Xenviron_get(environment, buffer int32) int32 { return 0 }
func (r *refusals) Xenviron_sizes_get(count, size int32) int32 {
	r.put32(count, 0)
	r.put32(size, 0)
	return 0
}

// The module leaving by itself: its C code gave up. The child falls with it.
func (r *refusals) Xproc_exit(code int32) {
	panic(fmt.Sprint("the interpreter left with code ", code))
}

// Files by their descriptor: there is none, not even the three every program
// has. What the interpreter's C code would print goes nowhere.
func (r *refusals) Xfd_close(int32) int32                             { return noSuchDescriptor }
func (r *refusals) Xfd_fdstat_get(a, b int32) int32                   { return noSuchDescriptor }
func (r *refusals) Xfd_fdstat_set_flags(a, b int32) int32             { return noSuchDescriptor }
func (r *refusals) Xfd_prestat_get(a, b int32) int32                  { return noSuchDescriptor }
func (r *refusals) Xfd_prestat_dir_name(a, b, c int32) int32          { return noSuchDescriptor }
func (r *refusals) Xfd_read(a, b, c, d int32) int32                   { return noSuchDescriptor }
func (r *refusals) Xfd_readdir(a, b, c int32, d int64, e int32) int32 { return noSuchDescriptor }
func (r *refusals) Xfd_seek(a int32, b int64, c, d int32) int32       { return noSuchDescriptor }
func (r *refusals) Xfd_write(a, b, c, d int32) int32                  { return noSuchDescriptor }

// Files by their path, and waiting on any: there is no such function.
func (r *refusals) Xpath_create_directory(a, b, c int32) int32   { return noSuchFunction }
func (r *refusals) Xpath_filestat_get(a, b, c, d, e int32) int32 { return noSuchFunction }
func (r *refusals) Xpath_filestat_set_times(a, b, c, d int32, e, f int64, g int32) int32 {
	return noSuchFunction
}
func (r *refusals) Xpath_open(a, b, c, d, e int32, f, g int64, h, i int32) int32 {
	return noSuchFunction
}
func (r *refusals) Xpath_remove_directory(a, b, c int32) int32 { return noSuchFunction }
func (r *refusals) Xpath_rename(a, b, c, d, e, f int32) int32  { return noSuchFunction }
func (r *refusals) Xpath_unlink_file(a, b, c int32) int32      { return noSuchFunction }
func (r *refusals) Xpoll_oneoff(a, b, c, d int32) int32        { return noSuchFunction }

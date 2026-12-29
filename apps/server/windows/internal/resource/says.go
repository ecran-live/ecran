package resource

import (
	"bytes"
	"encoding/binary"
	"unicode/utf16"
)

// Says is what the program says it is, where Windows shows a file's own
// words: in a folder's details, and in what it asks before a program is run
// as an administrator.
var Says = [][2]string{
	{"CompanyName", "Ecran"},
	{"FileDescription", "Ecran Server"},
	{"InternalName", "Ecran Server"},
	{"OriginalFilename", "Ecran Server.exe"},
	{"ProductName", "Ecran Server"},
}

// Manifest is what the program asks of Windows: to be run as whoever opened
// it and never as an administrator by itself, to be drawn sharp on a screen
// that is scaled, and with the buttons Windows draws today.
const Manifest = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">
<assemblyIdentity type="win32" name="live.ecran.server" version="1.0.0.0"/>
<trustInfo xmlns="urn:schemas-microsoft-com:asm.v3"><security><requestedPrivileges><requestedExecutionLevel level="asInvoker" uiAccess="false"/></requestedPrivileges></security></trustInfo>
<dependency><dependentAssembly><assemblyIdentity type="win32" name="Microsoft.Windows.Common-Controls" version="6.0.0.0" processorArchitecture="*" publicKeyToken="6595b64144ccf1df" language="*"/></dependentAssembly></dependency>
<application xmlns="urn:schemas-microsoft-com:asm.v3"><windowsSettings><dpiAware xmlns="http://schemas.microsoft.com/SMI/2005/WindowsSettings">true/pm</dpiAware><dpiAwareness xmlns="http://schemas.microsoft.com/SMI/2016/WindowsSettings">PerMonitorV2</dpiAwareness></windowsSettings></application>
<compatibility xmlns="urn:schemas-microsoft-com:compatibility.v1"><application><supportedOS Id="{8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a}"/></application></compatibility>
</assembly>
`

// block is one block of a file's own words as Windows keeps them: its
// length, the length of its value, whether the value is text, its name, and
// then its value and the blocks under it, each begun on a fourth byte.
func block(name string, text bool, value []byte, valueLength int, under ...[]byte) []byte {
	var out bytes.Buffer
	kind := uint16(0)
	if text {
		kind = 1
	}
	binary.Write(&out, binary.LittleEndian, [3]uint16{0, uint16(valueLength), kind})
	out.Write(wide(name))
	pad(&out)
	out.Write(value)
	for _, b := range under {
		pad(&out)
		out.Write(b)
	}
	whole := out.Bytes()
	binary.LittleEndian.PutUint16(whole, uint16(len(whole)))
	return whole
}

// wide is a text as Windows keeps one: two bytes a letter, a nought after.
func wide(text string) []byte {
	var out bytes.Buffer
	binary.Write(&out, binary.LittleEndian, append(utf16.Encode([]rune(text)), 0))
	return out.Bytes()
}

func pad(out *bytes.Buffer) {
	for out.Len()%4 != 0 {
		out.WriteByte(0)
	}
}

// says is the file's own words. Its numbers of a version are noughts: the
// file is the same for every release, and a release's version is said by the
// list of what is installed and by the setup's own name.
func says() []byte {
	var fixed bytes.Buffer
	binary.Write(&fixed, binary.LittleEndian, [13]uint32{
		0xFEEF04BD, 0x00010000, // what this is, and its form
		0, 0, 0, 0, // the file's version and the product's
		0x3F, 0, // which flags are said, and none
		0x00040004, // for Windows
		1,          // a program
		0, 0, 0,
	})
	var texts [][]byte
	for _, pair := range Says {
		value := wide(pair[1])
		texts = append(texts, block(pair[0], true, value, len(value)/2))
	}
	// 0409 is English as the United States write it, 04B0 that the texts
	// are two bytes a letter.
	table := block("040904B0", true, nil, 0, texts...)
	spoken := block("Translation", false, []byte{0x09, 0x04, 0xB0, 0x04}, 4)
	return block("VS_VERSION_INFO", false, fixed.Bytes(), fixed.Len(),
		block("StringFileInfo", true, nil, 0, table),
		block("VarFileInfo", true, nil, 0, spoken))
}

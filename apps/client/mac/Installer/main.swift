import Foundation
import Installer

// The installer: the one program of the app that is outside the sandbox
// (README, "A newer version"). Everything it decides and does is the
// package's, where it is tested; this file starts it.
InstallerProgram.run(arguments: Array(CommandLine.arguments.dropFirst()), bundle: Bundle.main.bundleURL)

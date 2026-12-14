import Foundation

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Usage: HostSmoke <16 kHz mono WAV>\n".utf8))
    exit(2)
}

do {
    print(try HawramiTranscriber.transcribe(URL(fileURLWithPath: CommandLine.arguments[1])))
} catch HawramiTranscriber.Failure.emptyTranscript {
    print("")
} catch {
    FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
    exit(1)
}

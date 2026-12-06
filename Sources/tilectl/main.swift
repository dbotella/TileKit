import Foundation
import TileKit

@main
enum TilectlMain {
    static func main() async {
        let arguments = Array(CommandLine.arguments.dropFirst())
        let code = await MainActor.run {
            TilectlRunner.run(arguments: arguments)
        }
        exit(code)
    }
}

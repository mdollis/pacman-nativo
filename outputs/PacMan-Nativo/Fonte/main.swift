import AppKit
if CommandLine.arguments.contains("--version") {
    print("PAC-MAN \(appVersion) — regras arcade: quatro fantasmas, contadores e curvas corrigidos")
} else if CommandLine.arguments.contains("--self-test") {
    runTests()
} else {
    let app=NSApplication.shared
    app.setActivationPolicy(.regular)
    let delegate=AppDelegate()
    app.delegate=delegate
    app.run()
}

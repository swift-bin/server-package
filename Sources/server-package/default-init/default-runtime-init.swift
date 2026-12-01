import Foundation

/// Central source of truth for the generated server defaults, including older revisions
/// that we are allowed to auto-migrate.
enum ServerPackageDefaults {
    typealias TemplateVersion = Int

    enum State {
        static let previous : [TemplateVersion: String] = [
            1: """
            import Server

            let config = ServerConfig.externallyManagedProcess()
            """,

            2: """
            import Server
            import plate

            let config = ServerConfig.externallyManagedProcess(logLevel: .info)
            let logger = try? StandardLogger(name: config.name, minimumLevel: config.logLevel)
            """,

            3: """
            import HTTP
            import Server
            import Loggers

            let config = ServerConfig.externallyManagedProcess(logLevel: .info)
            let logger = try? StandardLogger(
                name: config.name,
                minimumLevel: config.logLevel,
                writeMode: .reset()
            )
            // use for ip addr aliasing (log anonymization)
            // let aliasbank = LogAliasBank()
            let activity: HTTPActivityCallback? = try? ServerActivityLog.files(minimumLevel: config.logLevel)
            """,

            4: """
            import HTTP
            import Server
            import Loggers

            let config = ServerConfig.externallyManagedProcess(logLevel: .info)
            let logger = try? StandardLogger(
                name: config.name,
                minimumLevel: config.logLevel,
                writeMode: .reset()
            )
            // use for ip addr aliasing (log anonymization)
            // let aliasbank = LogAliasBank()
            let events: ServerEventCallback? = try? ServerEventLog.files(minimumLevel: config.logLevel)
            """,
        ]

        /// Latest state.swift template (current default).
        // moved from import plate -> import Loggers (new lib)
        static let latest: String = """
        import HTTP
        import Server
        import Loggers

        let config = ServerConfig.externallyManagedProcess(logLevel: .info)
        let logger = try? StandardLogger(
            name: config.name,
            minimumLevel: config.logLevel,
            writeMode: .reset()
        )
        // Client addresses are left out of the event log by default; for stable
        // pseudonyms pass `clients: .pseudonym { … }` (Observability's ClientPseudonyms).
        let events: ServerEventCallback? = try? ServerEventLog.files(minimumLevel: config.logLevel)
        """

        /// All templates we consider "safe to auto-upgrade from".
        static var upgradeable: [String] {
            previous.map { $1 }
        }
    }

    // enum Runtime {
    enum App {
        static let previous : [TemplateVersion: String] = [
            1: """
            import Server

            @main
            struct AppRuntime {
                static func main() async throws {
                    let process = ServerProcess(
                        config: config,
                        routes: try routes()
                    )
                    // await process.run()
                    try await process.run()
                }
            }
            """,

            2: """
            import Server

            @main
            struct AppRuntime {
                static func main() async throws {
                    let process = ServerProcess(
                        config: config,
                        routes: try routes(),
                        logger: logger
                    )
                    // await process.run()
                    try await process.run()
                }
            }
            """,

            3: """
            import Server

            @main
            struct AppRuntime {
                static func main() async throws {
                    let process = ServerProcess(
                        config: config,
                        routes: try routes(),
                        logger: logger,
                        activity: activity
                    )
                    // await process.run()
                    try await process.run()
                }
            }
            """
        ]

        /// Latest app.swift template.
        static let latest: String =
            template(
                throwingProcess: false
            )

        static func template(
            throwingProcess: Bool,
            eventsArgument: String = "events: events"
        ) -> String {
            let run = throwingProcess
                ? "try await process.throwing.run()"
                : "await process.run()"

            return """
            import Server

            @main
            struct App {
                static func main() async throws {
                    let process = ServerProcess(
                        config: config,
                        routes: try routes(),
                        logger: logger,
                        \(eventsArgument)
                    )

                    \(run)
                }
            }
            """
        }

        /// Includes the latest templates from before `ServerEvent` replaced the activity callback.
        static var upgradeable: [String] {
            previous.map { $1 } + [false, true].map {
                template(
                    throwingProcess: $0,
                    eventsArgument: "activity: activity"
                )
            }
        }
    }
}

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

            5: """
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
            """,
        ]

        /// Latest state.swift template (current default): state as a type.
        static let latest: String = """
        import Loggers
        import Server

        /// What the service needs before it serves. A required value is loaded with
        /// `try`: if it is missing, the start fails and is recorded in
        /// `<runtime>/startup.json` instead of the service running without it.
        struct State: ServerProcess.State {
            let config: ServerConfig
            let logger: StandardLogger
            let events: ServerEventCallback?

            static func load() async throws -> Self {
                let config = ServerConfig.externallyManagedProcess(
                    logLevel: .info
                )

                return Self(
                    config: config,
                    logger: try config.runtime.logger(
                        minimumLevel: config.logLevel
                    ),
                    events: try ServerEventLog.files(
                        runtime: config.runtime,
                        minimumLevel: config.logLevel
                    )
                )
            }
        }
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

        /// Latest bin.swift template: `ServerProcess.Main` loads the state and runs.
        static let latest: String = """
        import Server

        @main
        enum App: ServerProcess.Main {}
        """

        /// The app.swift shape before `ServerProcess.Main`, kept to recognize files
        /// generated from it.
        static func template(
            throwingProcess: Bool,
            eventsArgument: String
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

        /// Earlier app.swift templates: before `ServerEvent` (activity callback) and
        /// before `ServerProcess.Main` (events passed by hand), both run styles.
        static var upgradeable: [String] {
            previous.map { $1 } + [false, true].flatMap { throwing in
                ["activity: activity", "events: events"].map {
                    template(
                        throwingProcess: throwing,
                        eventsArgument: $0
                    )
                }
            }
        }
    }
}

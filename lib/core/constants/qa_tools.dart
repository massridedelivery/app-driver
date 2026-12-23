/// Compile-time switch for QA-only tools. Off unless the build passes
/// `--dart-define=QA_TOOLS=true`, so store builds carry no entry point and the
/// compiler drops the tools behind it.
const bool kQaToolsEnabled = bool.fromEnvironment('QA_TOOLS');

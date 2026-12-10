/// True only in the automated screenshot run on GitHub
/// (`--dart-define=VENN_SCREENSHOTS=true`). Never set in real builds.
///
/// In this mode the app uses a fixed location (Dortmund city centre) instead
/// of asking for GPS, because the test phone has no GPS and can't answer
/// permission pop-ups.
const bool kScreenshotMode = bool.fromEnvironment('VENN_SCREENSHOTS');

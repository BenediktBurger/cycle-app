// Pure logic for the F-Droid upstream-drift checker: parses the GitLab API
// responses fetched through [UpstreamFetcher], extracts the pinned recipe
// facts, compares them with the committed pin, the repo definitions and the
// raw buildserver files at the pinned and current commits.
//
// Public facade over the seam libraries below.

export 'fdroid_upstream_comparison.dart';
export 'fdroid_upstream_pin.dart';
export 'fdroid_upstream_recipe.dart';
export 'fdroid_upstream_report.dart';
export 'fdroid_upstream_toolchain.dart';

# Keep everything the tests write (session and security logs) out of the
# user's real data directory.
withr::local_options(
  list(counselor.data_dir = file.path(tempdir(), "counselor-tests")),
  .local_envir = testthat::teardown_env()
)
withr::local_envvar(
  c(
    COUNSELOR_SKIP = NA, COUNSELOR_ON_ERROR = NA, COUNSELOR_TTS = NA,
    COUNSELOR_MODEL = NA, COUNSELOR_VOICE_ID = NA, COUNSELOR_DATA_DIR = NA
  ),
  .local_envir = testthat::teardown_env()
)

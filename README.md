# build-tools

CMake modules and check scripts for C++ projects that hold their builds to strict, self-testing gates:

- a guard that keeps one build tree per OS and architecture;
- compiler warning flags, with warnings as errors by default;
- sanitizer flags, with canaries that prove the sanitizer is live;
- a clang-tidy gate, registered as ctest tests;
- compile and link options given to targets rather than directories, which CMake 4.5 asks for;
- checks of a project's own files: the CMake floor, the CI paths, the size of `CLAUDE.md`.

Each module and check carries its own tests. A project takes a tagged release, so that a fix is made here once and
reaches the project when it moves its pin.

**Status:** planning; nothing is released yet. The design is
[plan shared-build-tooling](docs/plans/shared-build-tooling.md), tracked in
[build-tools#1](https://github.com/tomlin256/build-tools/issues/1).

## License

MIT. See [LICENSE](LICENSE).

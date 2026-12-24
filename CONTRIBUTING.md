# Semantic Release Setup

Commit messages follow the format used by [semantic-release](https://github.com/semantic-release/semantic-release).

## Commit Message Format

This project follows the [Conventional Commits](https://www.conventionalcommits.org/) specification. Each commit message should be structured as follows:

```
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

### Types

- **feat**: A new feature (triggers a minor release)
- **fix**: A bug fix (triggers a patch release)
- **docs**: Documentation only changes (triggers a patch release)
- **style**: Changes that don't affect code meaning (triggers a patch release)
- **refactor**: Code change that neither fixes a bug nor adds a feature (triggers a patch release)
- **perf**: Performance improvements (triggers a patch release)
- **test**: Adding or updating tests
- **build**: Changes to build system or dependencies
- **ci**: Changes to CI configuration
- **chore**: Other changes that don't modify src or test files

### Breaking Changes

To trigger a major release, add `BREAKING CHANGE:` in the footer or add `!` after the type:

```
feat!: major change to API

BREAKING CHANGE: API endpoints have been restructured
```

## Examples

```bash
# Triggers a patch release
git commit -m "fix: resolve hydration error in page component"

# Triggers a minor release
git commit -m "feat: add new contact form component"

# Triggers a major release
git commit -m "feat!: redesign entire portfolio layout"

# No release
git commit -m "chore: update README"
```

## Releases

Automatic releases are not set up at the moment: there is no semantic-release configuration or release workflow in this repo. Merging to `main` deploys the site, but does not create a version, changelog or GitHub release.

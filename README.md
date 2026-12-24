# Portfolio Website

A modern, responsive portfolio website showcasing my projects, skills, and experience. Built with Next.js 16, React 19, and TypeScript, with checks and deployments automated through GitHub Actions.

## 🌐 Live Site

[ethandgreen.com](https://ethandgreen.com)

## ✨ Features

- **Responsive Design** - Optimized for all devices with mobile-first approach
- **Analytics Tracking** - Real-time page view tracking using AWS DynamoDB
- **Resume Downloads** - Track resume downloads with DynamoDB integration
- **Clean UI/UX** - Modern interface with smooth animations and transitions
- **SEO Optimized** - Properly structured HTML and meta tags for search engines
- **Automated Deployments** - Merging to `main` checks and deploys the site and its Lambda

## 🛠️ Tech Stack

### Frontend

- Next.js 16
- React 19
- TypeScript
- Tailwind CSS

### Backend & Infrastructure

- **AWS Amplify Hosting** - Builds and serves the Next.js site
- **AWS Lambda (Python 3.12) and API Gateway** - Tracking API
- **AWS DynamoDB** - Page views and resume downloads
- **GitHub Actions** - Checks and deployments

## 📁 Project Structure

```
app/                       # Pages, components, hooks and API routes
lib/                       # Server code shared by API routes
lambda/portfolio-handler/  # Tracking Lambda and its tests
scripts/                   # Deploy scripts and one-time AWS setup
.github/workflows/         # Check and deploy workflow
amplify.yml                # Amplify build settings
```

## 🚀 Deployment

Pull requests run lint, type checks, tests and a build. Merging to `main` runs them again, then:

1. Deploys the Lambda and tests it. If the test fails, the previous code is restored and the site is not deployed.
2. Starts the Amplify build for that commit and waits for it to finish.

GitHub signs in to AWS with a short-lived role, so no AWS keys are stored. The one-time setup is in `scripts/setup-aws.sh`.

## 📊 Analytics

The website tracks the following metrics using AWS DynamoDB:

- **Page Views** - Total visits to the portfolio
- **Resume Downloads** - Number of times the resume has been downloaded

The browser calls the site's own `/api/analytics` route, which calls the Lambda. Stats are cached for one minute.

## 🔧 Local Development

```bash
git clone https://github.com/edg35/portfolio-next.git
cd portfolio-next
npm install
npm run dev
```

Then visit `http://localhost:3000`. Live stats and the bookshelf need these in `.env`:

| Variable            | Purpose                            |
| ------------------- | ---------------------------------- |
| `LAMBDA_URL`        | Address of the tracking API        |
| `GOODREADS_RSS_URL` | RSS link of your Goodreads shelf   |

The tracking API accepts only signed requests from the live site, so stats show `-` locally.

Run the checks:

```bash
npm run lint && npm run typecheck && npm test
(cd lambda/portfolio-handler && python3 -m unittest)
bash scripts/test-deploy.sh
```

## 📝 Making Changes

Use these commit message prefixes. Releases are not automated at the moment; the version bumps show what each type means:

### Commit Message Prefixes

| Prefix             | Description             | Version Bump              | Example                            |
| ------------------ | ----------------------- | ------------------------- | ---------------------------------- |
| `feat:`            | New feature             | **Minor** (1.0.0 → 1.1.0) | `feat: add contact form`           |
| `fix:`             | Bug fix                 | **Patch** (1.0.0 → 1.0.1) | `fix: correct mobile navigation`   |
| `docs:`            | Documentation only      | **Patch**                 | `docs: update README`              |
| `style:`           | Code style/formatting   | **Patch**                 | `style: fix indentation`           |
| `refactor:`        | Code refactoring        | **Patch**                 | `refactor: simplify script logic`  |
| `perf:`            | Performance improvement | **Patch**                 | `perf: optimize image loading`     |
| `test:`            | Adding tests            | No release                | `test: add validation tests`       |
| `chore:`           | Maintenance tasks       | No release                | `chore: update dependencies`       |
| `BREAKING CHANGE:` | Breaking changes        | **Major** (1.0.0 → 2.0.0) | `feat!: redesign portfolio layout` |

**Note:** Breaking changes can also be indicated by adding `!` after the type (e.g., `feat!:`) or by including `BREAKING CHANGE:` in the commit body.

### Commit Examples

```bash
# New feature (minor version bump)
git commit -m "feat: add project filtering by category"

# Bug fix (patch version bump)
git commit -m "fix: resolve image loading issue on Safari"

# Documentation update (patch version bump)
git commit -m "docs: add deployment instructions"

# Breaking change (major version bump)
git commit -m "feat!: migrate to new analytics system

BREAKING CHANGE: The old analytics API is no longer supported"
```

## 📄 License

This project is open source and available under the [MIT License](LICENSE).

## 📝 Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines on commit message format and semantic versioning.

## 🤝 Contact

Feel free to reach out through the contact form on the website or connect with me on [LinkedIn](https://www.linkedin.com/in/ethan-green-98b4271a1/).

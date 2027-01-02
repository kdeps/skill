# Publishing to kdeps.io

Every agent (workflow), standalone component, and agency the skill creates must be
**registry-ready**: a name, version and description under `metadata:`, LLM-agnostic
YAML, and a publish path via [kdeps.io](https://kdeps.io).

This skill repo itself is **not** a registry package — it is a coding-agent
skill installed via `npx skills add https://github.com/kdeps/skill --skill kdeps`.
The projects the skill scaffolds **are** registry packages.

## Package types

| User creates | Manifest `kind` | Package `type` | Archive (`kdeps build --to package`) |
|---|---|---|---|
| Agent (workflow) | `Workflow` | `workflow` | `.kdeps` |
| Standalone component | `Component` | `component` | `.komponent` |
| Agency | `Agency` | `agency` | `.kagency` |

The type comes from the manifest `kind`.

## Package root layout

### Workflow (agent)

```
my-agent/
|-- kdeps.pkg.yaml
|-- workflow.yaml
`-- resources/
```

### Standalone component

The **component directory** is the package root — not the parent workflow that
calls it locally.

```
my-component/
|-- kdeps.pkg.yaml
|-- component.yaml      # inputs, output and the resources: list
|-- .env                # optional
`-- README.md           # optional
```

### Agency

```
my-agency/
|-- kdeps.pkg.yaml          # one manifest for the whole agency
|-- agency.yaml
`-- agents/
    |-- greeter/
    |   |-- workflow.yaml   # no separate kdeps.pkg.yaml per sub-agent
    |   `-- resources/
    `-- responder/
        |-- workflow.yaml
        `-- resources/
```

Sub-agents under `agents/` are bundled inside the agency archive — they are not
separate registry packages.

## kdeps.pkg.yaml

Optional. The name, version, description and type come from `workflow.yaml`,
`agency.yaml` or `component.yaml`; this file adds the license and tags:

```yaml
license: Apache-2.0
tags: [invoice, pdf]
```

It can repeat the other fields, and they must then match the project file.

Scaffold from existing metadata (run from the package root). In a file that is there, only the
name, version, type and description change; the license and tags stay. It needs PyYAML:

```bash
scripts/scaffold-pkg.sh .    # in a project the skill created
# or from this skill repo:
/path/to/kdeps-skill/skills/kdeps/scripts/scaffold-pkg.sh ./my-agent
```

```yaml
name: my-agent              # registry install name (kdeps install my-agent)
version: "1.0.0"            # must match metadata.version in workflow.yaml / agency.yaml / component.yaml
type: workflow              # workflow | component | agency
description: "One-line summary shown on kdeps.io"
license: Apache-2.0         # SPDX identifier; recommended
tags:
  - llm
  - api
```

Field rules:

- `name` — lowercase, alphanumeric + hyphens; unique on the registry. **Must
  match `metadata.name`** in the co-located manifest (`workflow.yaml`,
  `component.yaml`, or `agency.yaml`). Official first-party packages may use a
  `kdeps-` prefix in both places.
- `version` — semantic version string; **must match `metadata.version`**.
- `type` — one of `workflow`, `component`, `agency` (validated by the CLI).
- `description` — shown in search results; `kdeps verify` warns when there is none.

## LLM-agnostic verification

Registry packages must not ship hardcoded secrets. Run before every publish:

```bash
kdeps verify .
```

| Finding | Severity | Fix |
|---|---|---|
| Hardcoded `apiKey`, tokens, passwords | ERROR (blocks publish) | Use `env('VAR')` or leave empty |
| A key in any text file (`sk-...` in a script or README) | ERROR | Read it with `env('NAME')` or `secret('NAME')` |
| A `.env` or `.env.staging` that git does not ignore | ERROR | Add `.env`, `.env.*` and `!.env.example` to `.gitignore` (`kdeps new` does) |
| A SQLite file that a release would publish | WARN | Add `data/*.db` to `.gitignore` |
| No name or version, or another one in `kdeps.pkg.yaml` | ERROR | Change `metadata:` in the project file |
| A fixed `chat.model` that is not `pybot` or an expression | WARN | Every user then needs that model. `name: pybot` (what `kdeps new` writes) gives no warning: the user picks a model with `kdeps model NAME` |

Credentials, DSNs, and API keys belong in `~/.kdeps/config.yaml` or environment
variables — never in `workflow.yaml`, `component.yaml`, or `agency.yaml`.

## Local packaging

```bash
kdeps build --to package .   # workflow -> .kdeps, component -> .komponent, agency -> .kagency
kdeps install ./my-agent-1.0.0.kdeps   # install from local archive
```

To share one file with no registry: send `dist/NAME-VERSION.kdeps` (`kdeps build --to package .
--output dist/`). The other person needs kdeps only and types `kdeps run NAME-VERSION.kdeps
--dev` in the folder with the file, or `kdeps install ./NAME-VERSION.kdeps` and then
`kdeps run NAME --dev`. For a newer file: `kdeps upgrade ./NAME-NEWVERSION.kdeps`.

For components, ship a `README.md` (inputs and output) and, when the
component reads `env()` variables, a `.env` template listing them.

## Publish to kdeps.io

Publishing is GitHub-hosted. The registry indexes formula files; packages live
in the author's repo.

```bash
# 1. Validate
kdeps validate .
kdeps verify .

# 2. Commit, and push the branch and a tag (v and metadata.version) to a PUBLIC GitHub repository.
#    The user makes the repository: https://github.com/new?name=my-agent&visibility=public
git tag v1.0.0 && git push -u origin HEAD v1.0.0

# 3. Print the formula (downloads the release, computes SHA256)
kdeps publish      # in the project folder; names each step that is missing

# 4. Open a PR to https://github.com/kdeps/registry
#    Save output as formulas/<name>.yaml
```

A published version stays for good: ask the user before you push, and before you open the pull
request. The same steps for a person: https://kdeps.io/publish

A repository of your own with a `formulas/` folder is a registry too: save the formula
there, and `kdeps install <owner>/<repo>/<name>` works with no setup.

After merge, consumers install from anywhere:

```bash
kdeps search my-agent             # text, or /regex/; assets show as their id (tools/web_search)
kdeps install my-agent
kdeps install my-agent@1.0.0
kdeps install owner/repo          # the newest code of a public GitHub repository, or its address
kdeps install owner/repo@v1.2.0   # a tag, branch or commit; owner/repo:folder for one package of many
kdeps run my-agent                # run it; its files are in ~/.kdeps/agents/my-agent
kdeps upgrade --check             # lists newer versions; installs nothing
kdeps upgrade my-agent            # keeps .env and added files; a file you changed stays as FILE.bak
kdeps uninstall my-agent          # stops when the agent has data; --delete-data deletes it too
kdeps list                        # installed packages with version and source; --assets for kdeps' own
kdeps list components             # one shelf
```

To release an update: raise `metadata.version`, run `kdeps validate`, `kdeps test` and
`kdeps verify`, commit, push a new tag (`git tag v1.1.0 && git push --tags`; never move an old
tag: the checksum of its formula would no longer match), run `kdeps publish
<owner>/<repo>@v1.1.0` and put the output in place of the whole `formulas/<name>.yaml` in the
same registry. The people who installed it then type `kdeps upgrade --check` and
`kdeps upgrade <name>`. A kdeps up to v3.47.0 looks for the update of a package from
`<owner>/<repo>/<name>` only when `<owner>/<repo>` is under `registries:` in
`~/.kdeps/config.yaml`. `kdeps publish` with the address of an archive prints no `github:`
line: add `github: <owner>/<repo>`.

kdeps' own assets are published as `base-<type>-<name>` formulas (for example
`base-tool-web_search`). Install them by id: `kdeps install tools/web_search`.

### Paid packages

A formula with a `pricing:` block is a paid package; `kdeps search` and `kdeps info` show
the price.

```bash
kdeps store buy invoice-agency    # prints the price and the page on kdeps.io where you pay
kdeps store activate              # asks for the license key that kdeps.io mailed; --key, or stdin
kdeps install invoice-agency      # sends the key with the download
kdeps store license               # what the key covers; kdeps store deactivate removes it
kdeps install finance-pack --group ledger   # one group of an asset pack
```

- The key is in `~/.kdeps/license.key`; in CI set `KDEPS_KEY`. kdeps sends it only to
  kdeps.io, for a paid download. A buyer needs no account.
- A paid package runs in ask mode when no `KDEPS_PERMISSION_MODE` is set: each step that can
  change something asks, and with no one to answer (a server, a schedule) kdeps refuses it.
  `kdeps trust NAME` ends the questions for the installed version; only the user decides that.
  `kdeps info NAME` lists what its files can do: a reading of the files, not a safety check.
- Each copy names the buyer and the order in `KDEPS-LICENSE.txt`. It is for the buyer and
  their organization: never publish, share or resell it.
- When a subscription ends, what is installed runs on; `install` and `upgrade` of that
  package stop.

To sell: `kdeps store seller login` (GitHub device code; the GitHub name is the seller name),
`kdeps store seller payouts` (prints the Stripe page for bank details; again later to change them), then

```bash
kdeps build --to package .
kdeps publish invoice-agency-1.2.0.kagency --monthly 15     # or --one-time 49; at least 5 US dollars
# an asset pack has no project file: name it
kdeps publish finance-pack.tar.gz --name finance-pack --version 1.0.0 --type asset-group --monthly 15
```

`kdeps publish` uploads the archive, and the package is on sale at once, with no pull request. Run
it again for another price; a new version needs a new `metadata.version`. The page on kdeps.io shows
the `README.md` of the archive: write it for a buyer. Name what a buyer must not get, such as
`evals` from `kdeps feedback --save`, in `.kdepsignore`. Do not follow the `git` steps of
`kdeps verify` for a paid package: they make the project public. kdeps.io keeps 15% of each payment. It refuses an archive over 50 MB or with a `.env` or a
private key in it, and a published version does not change. `kdeps store seller` shows sales,
the balance and the "Verified seller" badge; `kdeps store seller trace PATH` says who bought a copy
that you found; the token is in `~/.kdeps/seller.token` (`KDEPS_SELLER_TOKEN` in CI). Never
run `kdeps store buy`, `kdeps publish` or `kdeps store seller` for the user without their yes: they
spend or earn money.

### Offline mirror

`kdeps mirror DIR` copies every registry index, package archive, kdeps asset and
PyBot (the model of a new project) into one folder. Point an air-gapped machine at it:

```bash
kdeps mirror /mnt/kdeps-mirror                     # on a machine with the internet
export KDEPS_REGISTRY_MIRROR=/mnt/kdeps-mirror     # or https://mirror.internal/kdeps
kdeps upgrade --check && kdeps install my-agent    # reads only from the mirror
kdeps new my-agent                                 # runs with no internet
```

Copy the kdeps archive and local models (`~/.kdeps/models`) yourself. `kdeps doctor`
checks that the mirror answers. For a mirror made before v3.41.0, run `kdeps mirror DIR`
again to add PyBot.

### Signed formulas

An author signs a formula with an SSH key; the `.sig` file goes next to the
formula in the registry PR:

```bash
ssh-keygen -Y sign -n kdeps-formula -f ~/.ssh/id_ed25519 formulas/my-agent.yaml
```

Trusted keys live in `~/.kdeps/config.yaml`, never in `workflow.yaml`:

```yaml
registry_keys:
  acme/tools:
    - ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAA... alice
require_signed: false   # true: install only formulas with a trusted signature
```

## Checklist before finishing

When scaffolding any distributable project, ensure:

1. `metadata:` has `name`, `version` and `description`.
2. `kdeps.pkg.yaml`, when there is one, has the same version.
3. `.gitignore` has `.env`.
4. No hardcoded secrets — `kdeps verify` passes with zero errors.
5. `kdeps validate` passes on the package root, with no warnings.
6. Optional: `kdeps build --to package` succeeds.
7. Tell the user the publish steps (tag, `kdeps publish`, PR) if they want a registry listing.

## Common mistakes

- Putting `kdeps.pkg.yaml` in a parent workflow directory when publishing a
  **standalone component** (belongs next to `component.yaml`).
- `type: agent` — invalid; use `type: workflow`.
- Version mismatch between `kdeps.pkg.yaml` and `metadata.version`.
- Hardcoded API keys in YAML (verification ERROR).
- Embedding a component only under `components/` of a workflow when the user wants
  others to install it: give it a repository or a formula of its own.
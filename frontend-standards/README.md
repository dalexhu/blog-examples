# What a frontend toolchain stops, and what it lets through

Two small projects. The script makes the same kind of mistakes in several places
and shows which check notices.

- [app](app/): TypeScript with ESLint, Prettier, Husky and lint-staged. Two sets of
  rules, a warning, a commit hook, a fresh clone, Windows line endings, and strict
  rules for a project that already breaks them.
- [vue](vue/): Vue components with eslint-plugin-vue and vue-tsc. Checks that skip
  `.vue` files, a misspelled component, a changed prop, imports into another
  feature's folder, and a file name with the wrong case.

Each has a `demo.sh` that runs inside its container. The two run at the same time.

## Requirements

Docker, and bash on your computer. The first run downloads `node:22-alpine` and
the npm packages.

## Run

    ./run.sh

## Expected output

    # TypeScript: rules, hooks and line endings
      the project as it is, npm run check                     passes
    == two sets of rules, one mistake
      lint:dev                                                passes
      types:dev (strict is off)                               passes
      types (strict is on)                                    stops: Object is possibly 'undefined'
      opening user 2                                          stops: TypeError: Cannot read properties of undefined
      the commit hook, which only lints                       passes
    == a warning does not stop anything
      eslint src                                              passes
      eslint src --max-warnings 0                             stops: too many warnings
    == the hook looks at the files in the commit, not at the ones that use them
      rename a field in user.ts, commit                       passes
      npm run check afterwards                                stops: src/page.ts(5,22): error TS2339
    == half of a file is staged
      eslint --fix, prettier, git add                         both halves are committed
      lint-staged                                             only the staged half is committed
    == ways around the hook
      commit a debugger statement                             stops: Unexpected 'debugger' statement
      the same, .husky/pre-commit not executable              stops: Unexpected 'debugger' statement
      the same with --no-verify                               passes
      in a fresh clone, before npm install                    passes
      npm run check there                                     stops: Unexpected 'debugger' statement
    == a Windows editor saves page.ts with CRLF, nothing else changed
      without .gitattributes                                  12 changed lines
      with "* text=auto eol=lf"                               0 changed lines
    == strict rules for a project that already has 3 violations
      eslint                                                  stops: 3 problems
      eslint --suppress-all, writes a list of the 3           passes
      eslint                                                  passes
      eslint, one new violation in another file               stops: 1 problem
      eslint, one old violation fixed                         stops: suppressions left that do not occur anymore
      eslint --prune-suppressions, the list is now 2          passes
      same file, same rule, one old any replaced by a new one passes
      the count is still two                                  passes
      a third any in the same file                            stops: problem
      regenerating the list hides the increase                passes
      compare with the original list                          stops: suppression budget exceeded

    # Vue: components, names and folders
      the project as it is, npm run check                     passes
      the page                                                <section><p>Ann</p><button type="button">Pay</button></section>
    == the checks of the first project, on a .vue file
      eslint without the Vue plugin, a debugger in it         passes
      tsc, a number passed to a text prop                     passes
      eslint with the Vue plugin                              stops: Unexpected 'debugger' statement
      vue-tsc                                                 stops: Type 'number' is not assignable to type 'string'
    == a component name with a typing mistake, <UserCrad>
      vue-tsc                                                 passes
      eslint, vue/no-undef-components                         stops: '<UserCrad>' component has been used, but not defined
      the page                                                <section><button type="button">Pay</button></section>
    == a component changes its own prop
      eslint, vue/no-mutating-props                           stops: Unexpected mutation of "user" prop
    == orders reaches into the folder of users, three ways
      '@/features/users/UserCard.vue', first rule             stops: import is restricted
                                      the full rule           stops: Import a feature through its index.ts
      '../users/UserCard.vue', first rule                     passes
                               the full rule                  stops: Import a feature through its index.ts
      import('@/features/users/UserCard.vue'), first rule     passes
                                              the full rule   stops: Import a feature through its index.ts
      shared/ uses a feature                                  stops: shared/ must not use a feature
    == the file is UserCard.vue, the import says ./Usercard.vue
      vue-tsc                                                 stops: Cannot find module './Usercard.vue'
      vue-tsc, with a declare module '*.vue' in the project   passes
      the page                                                stops: Failed to load url ./Usercard.vue

## Clean up

The containers and the images they run from are removed when the script ends. The
image `node:22-alpine` stays, and so does Docker's build cache.

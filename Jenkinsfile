// CliScrollMenu: tests the module, packages it and, on main, releases it to the PowerShell Gallery.
//
// STAGES: Checkout -> Version (both on the controller) -> Test and package (agent `windows-x64`: build.ps1
// runs the Pester tests on Windows PowerShell 5.1 and stages the module in Release\CliScrollMenu with the
// version stamped in, then publish.ps1 -Folder publishes that to a folder, as a trial of the publishing
// tools that needs no key) -> Release (main only, and only when everything before it is green).
//
// VERSIONING: Scripts/ci-version.sh derives MAJOR.MINOR.PATCH from the newest v* git tag and the Conventional
// Commit prefixes since it (feat -> minor, a `!` or a BREAKING CHANGE footer -> major, anything else -> patch).
// Tags are the source of truth. The manifest in git keeps 0.0.0, the build stamps the real number into the
// staged copy and nothing is written back to the repo.
//
// RELEASE: the git tag FIRST (a number is consumed only once its tag exists), then the Gallery, then the
// GitHub release of the tag. A Gallery version can never be replaced, so a failure after the tag is a hard
// failure that leaves a gap. A rebuild of the tagged commit finds the tag on HEAD and carries on, publish.ps1
// skips a version that is already out and Scripts/github-release.ps1 a release that is already there.
//
// Credentials: Secret text `psgallery-api-key` (the Gallery API key, they expire after a year at most) and
// Secret text `ntfy-ci-token`, the ntfy access token (shared with the other jobs). The tag is pushed with
// the job's own checkout credential.
// Jenkins globals (all optional): CLISCROLLMENU_GIT_CREDENTIALS_ID, used when the pipeline can not see the
// checkout credential. CLISCROLLMENU_NTFY_URL, the ntfy topic address a failed or fixed build is announced
// to (none are sent when unset). CLISCROLLMENU_GITHUB_CREDENTIALS_ID, the Jenkins credential (Username with
// password: a GitHub user and a token that may write releases of the repository) the GitHub release is made
// with (none is made when unset).

// Push the build outcome to the ntfy topic in CLISCROLLMENU_NTFY_URL. A missing URL or credential is a log
// line, never a failed build. Only failures/aborts and the first green after a failure notify, so a healthy
// pipeline stays silent.
def notifyNtfy() {
    if (!env.CLISCROLLMENU_NTFY_URL) {
        echo 'ntfy: the Jenkins global CLISCROLLMENU_NTFY_URL is not set, build notification skipped'
        return
    }
    def result   = currentBuild.currentResult ?: 'SUCCESS'
    def previous = currentBuild.previousBuild?.result
    def fixed    = (result == 'SUCCESS' && previous != null && previous != 'SUCCESS')
    if (result == 'SUCCESS' && !fixed) { return }
    def priority = (result == 'SUCCESS') ? '1' : (result == 'UNSTABLE' ? '3' : '4')
    def title    = fixed ? "${env.JOB_NAME} ${currentBuild.displayName} fixed" : "${env.JOB_NAME} ${currentBuild.displayName} ${result}"
    try {
        withCredentials([string(credentialsId: 'ntfy-ci-token', variable: 'NTFY_TOKEN')]) {
            sh """curl -fsS -m 15 -H "Authorization: Bearer \$NTFY_TOKEN" -H "Title: ${title}" -H "Priority: ${priority}" \\
                  -H "Click: ${env.BUILD_URL}" -H "Tags: ${fixed ? 'white_check_mark' : 'x'}" \\
                  -d "${env.BUILD_URL}console" "\$CLISCROLLMENU_NTFY_URL" >/dev/null || true"""
        }
    } catch (ignored) {
        echo 'ntfy: credential ntfy-ci-token not configured, build notification skipped'
    }
}

// The GitHub release of the tag, made by Scripts/github-release.ps1 on the agent the caller holds: a link to
// the version on the Gallery and the package as a download. It is the notice of a release and not the release,
// that is the tag and the Gallery version. So an unset global or a credential that GitHub refuses is a log
// line, anything else that goes wrong makes the build UNSTABLE, and neither takes anything back. A rebuild of
// the tagged commit makes the release then. The token reaches the script as the environment variable
// GITHUB_TOKEN only.
def githubRelease(version) {
    def cred = env.CLISCROLLMENU_GITHUB_CREDENTIALS_ID
    if (!cred) {
        echo 'GitHub release skipped: the Jenkins global CLISCROLLMENU_GITHUB_CREDENTIALS_ID is not set'
        return
    }
    def status = null
    try {
        withCredentials([usernamePassword(credentialsId: cred, usernameVariable: 'GITHUB_USER', passwordVariable: 'GITHUB_TOKEN')]) {
            status = powershell(returnStatus: true, script: ".\\Scripts\\github-release.ps1 -Version ${version}; exit \$LASTEXITCODE")
        }
    } catch (e) {
        // a stop by a person or by the timeout goes on as a stop
        if (e instanceof org.jenkinsci.plugins.workflow.steps.FlowInterruptedException) { throw e }
        echo "GitHub release skipped: the Jenkins credential '${cred}' can not be used (${e})"
        return
    }
    if (status == 3) {
        echo "GitHub release skipped: GitHub refused the credential '${cred}'"
    } else if (status != 0) {
        currentBuild.result = 'UNSTABLE'
        echo "GitHub release of v${version} failed (exit ${status}, the console says why): the tag and the Gallery version are there, build this commit again to make it"
    }
}

// one build at a time: the Version and Release stages assume nobody else is making a tag
properties([disableConcurrentBuilds()])

node {
  try {
    def gitCred = null
    def version = null

    stage('Checkout') {
        deleteDir()
        checkout scm
    }

    stage('Version') {
        // The checkout does not promise tags, so fetch v* with the job's own credential first.
        try { gitCred = scm.userRemoteConfigs[0].credentialsId } catch (ignored) { gitCred = env.CLISCROLLMENU_GIT_CREDENTIALS_ID }
        if (gitCred) {
            withCredentials([sshUserPrivateKey(credentialsId: gitCred, keyFileVariable: 'TAG_KEY')]) {
                withEnv(['GIT_SSH_COMMAND=ssh -i "$TAG_KEY" -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new']) {
                    sh 'git fetch --no-tags origin "+refs/tags/v*:refs/tags/v*"'
                }
            }
        } else {
            echo 'no checkout credential visible to the pipeline: relying on the tags the checkout brought, no tag will be pushed'
        }
        version = sh(returnStdout: true, script: 'bash Scripts/ci-version.sh').trim()
        if (!(version ==~ /\d+\.\d+\.\d+/)) { error "Scripts/ci-version.sh did not produce a version: '${version}'" }
        currentBuild.displayName = "#${env.BUILD_NUMBER} v${version}"
        sh 'echo "version: $(bash Scripts/ci-version.sh) (counting from $(bash Scripts/ci-version.sh --base))"'
    }

    stage('Test and package') {
        // The agent has one executor, and the wait for it counts against this timeout as well.
        timeout(time: 30, unit: 'MINUTES') {
            node('windows-x64') {
                deleteDir()
                checkout scm
                try {
                    powershell ".\\build.ps1 -Version ${version} -TestResultPath results\\pester.xml"
                } finally {
                    junit testResults: 'results/pester.xml', skipPublishingChecks: true, allowEmptyResults: true
                }
                powershell '.\\publish.ps1 -Folder Release\\trial'
                stash name: 'module', includes: 'Release/CliScrollMenu/**, Release/trial/*.nupkg, publish.ps1, Scripts/github-release.ps1'
            }
        }
    }

    stage('Release') {
        if (env.BRANCH_NAME != 'main') {
            echo "branch '${env.BRANCH_NAME}' does not release, only main does"
        } else if (currentBuild.result != null && currentBuild.result != 'SUCCESS') {
            echo "Skipping the release: the build result is ${currentBuild.result}"
        } else if (!gitCred) {
            error 'no checkout credential visible to the pipeline: the tag can not be pushed, so nothing is released'
        } else {
            withCredentials([sshUserPrivateKey(credentialsId: gitCred, keyFileVariable: 'TAG_KEY')]) {
                withEnv(['GIT_SSH_COMMAND=ssh -i "$TAG_KEY" -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new', "VERSION=${version}"]) {
                    sh '''
                        set -e
                        if git rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null; then
                          [ "$(git rev-parse "v$VERSION^{commit}")" = "$(git rev-parse HEAD)" ] || { echo "tag v$VERSION already exists on another commit"; exit 4; }
                          echo "tag v$VERSION already on HEAD: a rebuild of the release"
                        else
                          base=$(bash Scripts/ci-version.sh --base)
                          { echo "CliScrollMenu v$VERSION"; echo; git log --no-merges --format='- %s' "$base..HEAD"; } > "$WORKSPACE/.tagmsg"
                          git -c user.name=Jenkins -c user.email=jenkins@ci.invalid tag -a "v$VERSION" -F "$WORKSPACE/.tagmsg"
                          rm -f "$WORKSPACE/.tagmsg"
                          git push origin "refs/tags/v$VERSION"
                        fi
                    '''
                }
            }
            timeout(time: 30, unit: 'MINUTES') {
                node('windows-x64') {
                    deleteDir()
                    unstash 'module'
                    withCredentials([string(credentialsId: 'psgallery-api-key', variable: 'PSGALLERY_API_KEY')]) {
                        powershell '.\\publish.ps1'
                    }
                    githubRelease(version)
                }
            }
            echo "released v${version}: git tag v${version}, PowerShell Gallery CliScrollMenu ${version}"
        }
    }
  } catch (e) {
    // An `error` from any stage lands here: record it, notify, re-throw so Jenkins still marks the build
    // the way it always did.
    currentBuild.result = currentBuild.result ?: 'FAILURE'
    throw e
  } finally {
    notifyNtfy()
  }
}

// Job DSL: every job is a pointer to one Jenkinsfile in the pipeline repository.
// job name -> branch of the pipeline repository
[
    'deploy-dev'    : 'main',
    'deploy-dev-try': 'try',   // same target, but the pipeline comes from the branch under test
    'deploy-prod'   : 'main',
].each { jobName, pipelineBranch ->
    pipelineJob(jobName) {
        definition {
            cpsScm {
                lightweight(true)
                scriptPath('Jenkinsfile')
                scm {
                    git {
                        remote { url('git://zlab-jenkins-worker/pipelines.git') }
                        branch("refs/heads/${pipelineBranch}")
                    }
                }
            }
        }
    }
}

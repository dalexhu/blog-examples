// Prints the conditions that made the quality gate fail.
const [project] = process.argv.slice(2)
const get = async (path) => {
  const headers = { authorization: `Bearer ${process.env.SONAR_TOKEN}` }
  return (await fetch(`${process.env.SONAR_HOST_URL}/api/${path}`, { headers })).json()
}
const { projectStatus } = await get(`qualitygates/project_status?projectKey=${project}`)
for (const c of projectStatus.conditions.filter((c) => c.status === 'ERROR')) {
  console.log(`        ${c.metricKey} is ${Math.round(c.actualValue)}, the limit is ${c.errorThreshold}`)
}

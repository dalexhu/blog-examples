# S3 Object Lock, tried out locally

Shows what S3 Object Lock (write once, read many) stops and what it does not:

- an upload identity that can write, but not list, read, delete or choose a retention
- if a tool has to list, a permission for one prefix only
- another identity that can extend a retention, but not upload or shorten
- a DELETE without a version id only adds a delete marker; the locked version stays
- GOVERNANCE can be bypassed by an identity with the right permission, COMPLIANCE cannot
- a retention can be extended, not shortened; a legal hold has no end date
- an upload with a wrong checksum is rejected

**This is not AWS.** It runs against a local SeaweedFS server, which implements the same API calls. Other servers, and AWS itself, may differ in details. For AWS, rely on the [AWS documentation](https://docs.aws.amazon.com/AmazonS3/latest/userguide/object-lock.html) and repeat the test in a bucket of your own, with a retention of one day.

## Requirements

Docker, bash and about 1 GB for the two images. Tested with `chrislusf/seaweedfs:4.59` and `amazon/aws-cli:2.44.8`. No AWS account is needed. The keys in `s3.json` are made up.

## Run

```bash
./run.sh
```

It takes about a minute; half of that is waiting for a short retention to pass.

## Expected output

Every line with a check starts with `PASS`, and the last line is `All as expected.` The script exits with 0 in that case and with 1 otherwise. `denied` is the expected result for the attempts that the lock or the policy must stop.

## Clean up

The script removes its containers, volume and network when it ends, also after Ctrl-C. To remove the images as well:

```bash
docker rmi chrislusf/seaweedfs:4.59 amazon/aws-cli:2.44.8
```

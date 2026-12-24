# Encrypting backups with age

Streams a database dump through [age](https://age-encryption.org) and restores it, with the two sides kept apart:

- the **backup host** has two public keys and no private key;
- the **restore host** is the only container with the private keys.

It shows:

1. a dump encrypted for two recipients, with no plaintext dump written on the backup host;
2. what the backup host can check without being able to decrypt;
3. a restore drill, once with each key;
4. a dump that breaks half-way and is not published. `sqlite3 .dump` still exits with 0 and still ends with `COMMIT;` here, so the script looks for the error inside the stream;
5. a damaged file: age reports it, but has already written the part before the damage.

## Requirements

Docker, and internet access for the image build (Alpine 3.25, which ships age 1.4). The containers themselves run without a network. All data is made up.

## Run

```bash
./run.sh
```

It takes well under a minute.

## Expected output

The important lines:

```text
wrote demo.sql.gz.age for 2 recipients
cannot decrypt here, as intended
plaintext hash matches
integrity: ok
rows: 50000
the dump is incomplete
backup failed, as it should
nothing named broken on the NAS
exit code not zero, ... bytes already written
```

`plaintext hash matches` to `rows: 50000` appear twice, once per key.

## Clean up

`run.sh` removes its volumes (`zlab-age-*`) and its image (`zlab-age-demo`) when it ends. The base image `alpine:3.25` stays.

## Not for production as it is

- Both key pairs are created in one place and thrown away. Real private keys should not be on the backup host, and the spare should be kept somewhere else.
- The restore host writes the plaintext dump to its own `/tmp`. Use an encrypted or temporary disk for real data.
- The hashes sit next to the backup. They catch accidents, not someone who can replace both files.

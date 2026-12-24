"""Runs inside the Archery container: people, one resource group, one instance, one approval rule, one masked column."""
import os
import sys

sys.path.insert(0, "/opt/archery")
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "archery.settings")
import django

django.setup()

from django.contrib.auth.models import Group
from common.config import SysConfig
from sql.models import (DataMaskingColumns, DataMaskingRules, Instance, InstanceTag, ResourceGroup, Users,
                        WorkflowAuditSetting)

group, _ = ResourceGroup.objects.get_or_create(group_name="shop")

ids = []
for name, role in (("dev", "RD"), ("dba", "DBA")):
    user, _ = Users.objects.get_or_create(username=name, defaults={"display": name})
    user.set_password("fake-" + name)
    user.save()
    user.groups.add(Group.objects.get(name=role))
    user.resource_group.add(group)
    ids.append(str(user.id))

shop, _ = Instance.objects.get_or_create(instance_name="shop-primary", defaults=dict(
    type="master", db_type="mysql", host="mysql", port=3306, user="archery_shop", password="fake-shop"))
shop.resource_group.add(group)
shop.instance_tag.add(*InstanceTag.objects.filter(tag_code__in=("can_read", "can_write")))

# workflow types: 1 = asking for query access, 2 = running SQL. Both go to the DBA role.
for kind in (1, 2):
    WorkflowAuditSetting.objects.get_or_create(group_id=group.group_id, workflow_type=kind, defaults=dict(
        group_name=group.group_name, audit_auth_groups=str(Group.objects.get(name="DBA").id)))

DataMaskingRules.objects.get_or_create(rule_type=1, defaults=dict(
    rule_regex=r"(.{3})(.*)(.{4})", hide_group=2, rule_desc="phone"))
DataMaskingColumns.objects.get_or_create(instance=shop, table_schema="shop", table_name="customer",
                                         column_name="phone", defaults=dict(rule_type=1, active=True))

config = SysConfig()
for key, value in {
    "go_inception_host": "goinception", "go_inception_port": "4000",
    "inception_remote_backup_host": "mysql", "inception_remote_backup_port": "3306",
    "inception_remote_backup_user": "goinception_backup", "inception_remote_backup_password": "fake-backup",
    "data_masking": "true",
    "query_check": "true",           # if masking fails, return an error, not the raw rows
    "ban_self_audit": "true",        # nobody approves their own ticket
    "api_user_whitelist": ",".join(ids),
}.items():
    config.set(key, value)
print("set up")

"""Lab-only Secrets Manager rotator for standalone password secrets.

This demonstrates the four-step rotation protocol. It does not update or
authenticate against a database, so do not use it for production credentials.
"""

import logging
from datetime import datetime, timezone

import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

client = boto3.client("secretsmanager")


def lambda_handler(event, context):

    arn = event["SecretId"]
    token = event["ClientRequestToken"]
    step = event["Step"]
    logger.info(f"Step={step} SecretId={arn} Version={token}")

    metadata = client.describe_secret(SecretId=arn)
    if not metadata["RotationEnabled"]:
        raise ValueError(f"Secret {arn} is not enabled for rotation")

    
    versions = metadata["VersionIdsToStages"]
    if token not in versions:
        raise ValueError(f"Secret version {token} has no stage for rotation of secret {arn}")
    if "AWSCURRENT" in versions[token]:
        logger.info("Secret version %s already set as AWSCURRENT for secret %s.", token, arn)
        return
    elif "AWSPENDING" not in versions[token]:
        raise ValueError(f"Secret version {token} not set as AWSPENDING for rotation of secret {arn}")

    if step == "createSecret":
        create_secret(arn, token)
    elif step == "setSecret":
        set_secret(arn, token)
    elif step == "testSecret":
        test_secret(arn, token)
    elif step == "finishSecret":
        finish_secret(arn, token)
    else:
        raise ValueError(f"Invalid step parameter {step} for secret {arn}")

def create_secret(arn, token):
    try:
        client.get_secret_value(SecretId=arn, VersionId=token, VersionStage="AWSPENDING")
        logger.info("createSecret: pending version already exists, skipping")
        return
    except client.exceptions.ResourceNotFoundException:
        pass

    password = client.get_random_password(
        PasswordLength=32,
        ExcludeCharacters="/@\" '",
    ) ["RandomPassword"]

    client.put_secret_value(
        SecretId=arn,
        ClientRequestToken=token,
        SecretString=password,
        VersionStages=["AWSPENDING"],
    )
    logger.info("createSecret: new AWSPENDING version created")

def set_secret(arn, token):
    # This is a lab-only rotator, so we do not update any database or service.
    logger.info("setSecret: skipping for lab-only rotator")

def test_secret(arn, token):
    # This is a lab-only rotator, so we do not test any database or service.
    pending = client.get_secret_value(
        SecretId=arn, VersionId=token, VersionStage="AWSPENDING"
    )["SecretString"]
    if len(pending) !=32:
        raise ValueError(f"testSecret: pending password has the wrong length")
    logger.info("testSecret: pending password looks valid")

def finish_secret(arn, token):
    metadata = client.describe_secret(SecretId=arn)

    current_version = None
    for version, stages in metadata["VersionIdsToStages"].items():
        if "AWSCURRENT" in stages:
            if version == token:
                logger.info("finishSecret: version already marked as AWSCURRENT, no action needed")
                return
            current_version = version           
            break

    client.update_secret_version_stage(
        SecretId=arn,
        VersionStage="AWSCURRENT",
        MoveToVersionId=token,
        RemoveFromVersionId=current_version,
    )

    finished = datetime.now(timezone.utc).isoformat()
    logger.info(f"ROTATION_COMPLETE secret={arn} version={token} at={finished}")













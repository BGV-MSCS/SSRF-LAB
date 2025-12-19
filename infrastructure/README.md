To deploy the infrastucture we need run the below command.
$terraform destroy -var="key_name=App_Server_Key" -var='imds_http_tokens=optional' -var="my_ip=$(curl -s https://checkip.amazonaws.com)/32"

to disable the IMDSV we need to do that using the below command. 
$aws ec2 describe-instances --instance-ids <INSTANCE_ID> \
  --query "Reservations[].Instances[].MetadataOptions"

to disable the IMDSV we need to do that using the below command. 
$aws ec2 modify-instance-metadata-options \
  --instance-id <INSTANCE_ID> \
  --http-tokens optional \
  --http-endpoint enabled \
  --region us-east-2

we can test the Imdsv is enabled or not inside the ec2 server curl to Imdsv
$curl http://169.254.169.254/latest/meta-data/iam/security-credentials/


to revert the IMDSV to normal behaviour run the below commnd. 
$aws ec2 modify-instance-metadata-options \
  --instance-id <INSTANCE_ID> \
  --http-tokens required \
  --http-endpoint enabled \
  --region us-east-2

to do the exploit we need to have the prxy sever runnin to spinup the proxy server run the terraform script.
$terraform plan -var=<APP_KEY>
$terraform deploy -var=<APP_KEY>

terraform plan -var="key_name=App_Server_Key"

terraform apply -var="key_name=App_Server_Key"

Once we have the infrastucture we can deploy the app to proxy server that will capture the credentials 
$./deploy_proxy.sh <PROXY_PUBLIC_IP> /path/to/YOUR_KEY.pem
Ex: $./deploy_proxy.sh 18.223.196.175 ../../../../../Downloads/App_Server_Key.pem 

Once we have proxy we can test the user mistakenly access the wrong port instead of the orinal port To run demo.sh use below command
$ ./demo.sh <APP_IP> <PROXY_IP>

once we get the token we can expoit ec2 to cappture the metadata to do that run the 
$./exploit_metadata.sh <APP_PUBLIC_IP> "Bearer <token>"

once we have the credentials we can access the s3 bucket using the script.
$./exploit_s3.sh <METADATA_CREDS_JSON> <BUCKET_NAME>




{
  "name": "ssrf-lab-app",
  "version": "1.0.0",
  "main": "server.js",
  "dependencies": {
    "axios": "^1.12.2",
    "body-parser": "^1.20.3",
    "express": "^4.21.2",
    "jsonwebtoken": "^9.0.2"
  }
}
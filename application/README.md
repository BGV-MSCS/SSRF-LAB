To Deploy the app first we need to copy the project folders into the app diretory inside the ec2 instance to do that run below command

$ scp -i App_Server_Key.pem -r ../Documents/CourseWork/ScienceOfCyberSecurity-CS-459-01_CS-559-01/ssrf-lab/application ec2-user@<APP_SERVER_IP>:/home/ec2-user/app

Defence
$scp -i App_Server_Key.pem -r ./application ec2-user@3.148.199.185:/home/ec2-user/app

Once we have app run it using the below command
$./deploy.sh <EC2_PUBLIC_IP> /path/to/YOUR_KEY.pem
example: $./deploy.sh 18.227.46.129 ../../../../../Downloads/App_Server_Key.pem

Once app is deployed and running we can test the user access by runnig the test user script.
$./test_user.sh <APP_PUBLIC_IP>
# SSRF Attack and Defense: Cloud Metadata Credential Exfiltration and Mitigation in AWS

Server-Side Request Forgery (SSRF) remains one of the most dangerous vulnerabilities in cloud-native applications due to its ability to bypass network boundaries and exploit implicit trust within cloud infrastructure. This report presents a comprehensive, end-to-end security study that combines both an offensive SSRF attack and a defensive mitigation strategy within a single continuous narrative.
The project demonstrates how an SSRF vulnerability in a Node.js (Express) application deployed on AWS EC2 can be exploited to access the EC2 Instance Metadata Service (IMDS), steal temporary IAM credentials and exfiltrate data from Amazon S3. The report then details the design and implementation of a layered defense architecture consisting of detection, prevention and deception mechanisms and validates its effectiveness by re-executing the same attack against the secured system.
All infrastructure, applications, attacks and defenses were implemented and tested by the author in a controlled AWS environment for academic and educational purposes. The project highlights the real-world impact of SSRF vulnerabilities and demonstrates practical cloud security engineering techniques used to mitigate them.

## Introduction
Modern cloud applications frequently rely on server-side HTTP requests to fetch external resources such as images, API responses, webhooks and document previews. When these requests are influenced by unvalidated or insufficiently validated user input, applications become vulnerable to Server-Side Request Forgery (SSRF). SSRF allows attackers to coerce a trusted server into making unintended network requests, often targeting internal services that are inaccessible from the public internet.
In cloud environments such as Amazon Web Services (AWS), SSRF vulnerabilities can have particularly severe consequences. One of the most sensitive internal services exposed within AWS is the EC2 Instance Metadata Service (IMDS), which provides temporary IAM credentials to applications running on EC2 instances. If an attacker gains access to IMDS through SSRF, they can retrieve valid cloud credentials and interact directly with AWS services, potentially leading to large-scale data breaches, privilege escalation and infrastructure compromise.
This project was designed to study SSRF holistically. Rather than focusing only on exploitation or mitigation, the work intentionally combines both perspectives. Phase 1 demonstrates a realistic SSRF-based cloud attack resulting in credential theft and S3 data exfiltration. Phase 2 redesigns the same system with layered defenses and validates that the identical attack no longer succeeds. By combining both phases into a single report, this project emphasizes practical, real-world cloud security engineering grounded in attacker behavior.

## Project Goals and Contributions
The primary goal of this project was to gain hands-on experience with cloud security vulnerabilities and their mitigations by building, attacking and securing a real cloud application. The major contributions of this work include:
Design and deployment of a deliberately vulnerable Node.js (Express) application on AWS EC2
Configuration of IAM roles and permissions to simulate realistic cloud access patterns
Demonstration of an end-to-end SSRF attack against AWS Instance Metadata Service
Extraction and abuse of temporary IAM credentials
Successful exfiltration of data from Amazon S3
Design and implementation of a layered SSRF defense architecture
Validation of defensive controls through direct attack re-execution
This project reflects real-world security workflows where understanding attacker techniques is essential for designing effective and resilient defenses.

## System Architecture and Environment Setup
### Cloud Infrastructure
The cloud environment was provisioned using Terraform, following infrastructure-as-code best practices to ensure reproducibility and transparency. The architecture consisted of:
An Amazon EC2 instance running a Node.js (Express) web application
An IAM role attached to the EC2 instance with restricted read-only access to a specific S3 bucket
An Amazon S3 bucket containing sample files used to demonstrate data exfiltration
A separate proxy server used to inspect traffic and simulate authentication token leakage
The EC2 instance was intentionally configured with Instance Metadata Service Version 1 (IMDSv1) enabled. IMDSv1 allows unauthenticated HTTP GET requests to the metadata endpoint, making it particularly vulnerable to SSRF attacks. This configuration reflects legacy and misconfigured real-world environments and was intentionally chosen to demonstrate the full impact of SSRF exploitation.

### Application Design
The Node.js application was built using the Express framework and implemented JWT-based authentication to simulate a realistic production environment. Users were required to authenticate before accessing protected routes, including the /fetch endpoint. This endpoint allowed authenticated users to request external resources by supplying a URL, which the server then fetched on their behalf. Such functionality is commonly used for features like URL previews, webhook forwarding, or content aggregation. However, the application did not enforce sufficient validation or restriction on the destination of server-side requests. As a result, the /fetch endpoint became the primary attack surface, enabling SSRF exploitation against internal cloud services such as AWS IMDS.

## Normal Application Flow

This diagram illustrates the standard, legitimate workflow of the cloud application before any attack occurs. A user first authenticates by submitting valid credentials to the application’s login endpoint. After successful authentication, the application generates a JWT (JSON Web Token), which the user includes in the Authorization header for subsequent requests.
The application runs on an EC2 instance with an attached IAM role that grants permission to access a specific S3 bucket. When the application needs to interact with AWS services, it retrieves temporary credentials from the EC2 Instance Metadata Service (IMDSv2). Under normal operation, this metadata access is performed only by the application itself and the user never directly interacts with IMDS, IAM roles, or underlying AWS infrastructure. The application then uses these credentials to securely access AWS resources such as S3 and returns the requested data to the user.

## Identification of the SSRF Vulnerability
The /fetch endpoint accepted a user-supplied URL parameter and performed a server-side HTTP request to the specified destination without enforcing restrictions on IP ranges, protocols, or hostnames. Although the endpoint required valid authentication, it failed to differentiate between trusted external destinations and sensitive internal services. No allowlist, denylist, or network boundary checks were implemented to limit outbound requests. As a result, any authenticated user could abuse the endpoint to initiate arbitrary server-side requests. This effectively transformed the application into an internal proxy capable of accessing cloud-only resources such as the AWS Instance Metadata Service.

### Authentication and Token Handling
To exploit the SSRF vulnerability, a valid JWT token was first obtained through the application’s login endpoint, simulating a legitimate authenticated user. A proxy server was then used to capture and inspect HTTP traffic, illustrating how authentication tokens can be leaked, intercepted, or reused in real-world scenarios such as misconfigured proxies, insecure client environments, DNS hijacking, or accidental exposure. The captured token was subsequently reused to access the vulnerable /fetch endpoint without additional verification. This step demonstrates that SSRF attacks often rely on chained weaknesses rather than a single isolated flaw. Even when authentication mechanisms are present, inadequate request validation can still lead to severe security breaches.

### Exploitation of AWS Instance Metadata Service
Using the captured JWT token, the attacker supplied AWS Instance Metadata Service URLs (e.g., http://169.254.169.254/latest/meta-data/) to the vulnerable /fetch endpoint. Because the request was issued from within the EC2 instance, AWS treated it as a trusted internal request and returned metadata responses without requiring additional authentication. By issuing a sequence of carefully crafted metadata queries, the attacker was able to enumerate the environment and identify the IAM role attached to the EC2 instance. This process ultimately exposed temporary IAM credentials, including the access key ID, secret access key and session token. This step demonstrates how SSRF can bypass traditional network isolation and directly expose cloud credentials without requiring shell access or direct compromise of the underlying host.

### Credential Abuse and S3 Data Exfiltration
The stolen IAM credentials were configured in a local AWS CLI environment, allowing the attacker to authenticate as the compromised EC2 instance. Because the attached IAM role granted read access to Amazon S3, the attacker was able to interact with AWS services with the same privileges as the application itself. Using these credentials, the attacker successfully listed the contents of the target S3 bucket and downloaded stored objects to a local system. No additional security controls prevented this access, as the requests appeared legitimate to AWS. This step confirmed a complete attack chain, demonstrating how an SSRF vulnerability can escalate into full cloud data exfiltration.

## Phase 2: Defense Design and Implementation
After validating the attack, the application was redesigned with the goal of preventing SSRF exploitation while preserving legitimate functionality. Instead of relying on a single mitigation, a layered defense-in-depth architecture was implemented.
### Detection Layer
The detection layer inspects every requested URL before processing, acting as the first line of defense against SSRF attacks. Requests are carefully analyzed for known SSRF indicators, including link-local IP ranges such as 169.254.0.0/16, private IP ranges defined by RFC 1918, loopback addresses, AWS metadata service paths and internal hostnames such as localhost. In addition to basic pattern matching, the layer can perform DNS resolution checks and enforce protocol whitelisting to prevent attackers from bypassing filters through redirects or URL encoding. Detected SSRF attempts are logged in detail, including the source of the request and the suspicious URL and are exposed via a /status endpoint, providing real-time visibility into attempted attacks and overall system health. This continuous monitoring enables security teams to quickly respond to emerging threats and ensures that malicious internal requests are blocked before any sensitive data can be accessed.

### Prevention Layer
The prevention layer enforces strict URL validation rules, acting as a gatekeeper to stop potentially malicious requests from reaching internal or sensitive destinations. Requests targeting internal IP ranges, loopback addresses, private networks, or known service endpoints are immediately blocked, ensuring the application cannot be exploited as a network pivot point. Validation includes checking URL schemes, ports, and DNS resolutions to prevent attackers from bypassing controls through redirects or obfuscation techniques. To avoid revealing defensive logic, blocked requests do not return explicit error messages; instead, they are silently redirected to the deception layer, which allows security teams to gather intelligence on attack patterns without tipping off the attacker. This layered approach ensures that malicious requests are neutralized proactively while maintaining operational transparency and security monitoring.

### Deception Layer
The deception layer generates realistic but fake responses that closely mimic AWS Instance Metadata Service (IMDS) output. These responses are carefully structured to resemble legitimate JSON payloads containing IAM credentials, but the credentials are intentionally invalid and unusable. This deception strategy serves multiple security objectives: it prevents attackers from immediately detecting that their SSRF attempt has failed, it mitigates the risk of exposing any real secrets, and it enables threat intelligence gathering by logging attacker interaction patterns with the fake data. The layer can also incorporate dynamic response variations, such as simulated role expiration timestamps and region-specific metadata, to increase realism and reduce the likelihood of automated attack detection. By combining deception with detection and prevention mechanisms, this layer provides an additional defense-in-depth control, allowing security teams to analyze adversary techniques in real time while maintaining the integrity of sensitive infrastructure.

## Attack Re-Execution and Defense Validation
To rigorously evaluate the effectiveness of the implemented defense layers, the exact same SSRF attack techniques from Phase 1 were re-executed against the secured application without any modifications. This testing included both direct requests to internal endpoints and attempts to pivot through network-accessible services. The results demonstrated that all metadata requests returned only structurally valid but fake credentials, preventing any unauthorized disclosure of sensitive information. Attempts to authenticate with AWS CLI using these deceptive credentials consistently failed and no S3 objects or other internal resources could be accessed or exfiltrated. Additionally, all attack attempts were logged by the detection layer, providing detailed telemetry on the request patterns and sources. These outcomes confirmed that the layered defense architecture, comprising detection, prevention and deception, effectively neutralized the original SSRF attack chain, validated the resilience of internal services and provided actionable intelligence for ongoing monitoring and threat analysis.

## Implementation
Before starting, ensure you have an AWS account with appropriate IAM permissions and that your AWS CLI is authenticated using your access key and secret key.
### Step 1: Provision Infrastructure
First, navigate to the Infrastructure folder, which contains all the Terraform configuration files needed to provision the project environment. Using Terraform, deploy the required infrastructure by running the following command:

''' $ terraform apply -var="key_name=<KEY>" -var='imds_http_tokens=optional' -var="my_ip=$(curl -s https://checkip.amazonaws.com)/32" '''


This command will create and configure the necessary AWS resources, including EC2 instances, security groups and networking components. The key_name parameter specifies the SSH key to access the EC2 instances, while imds_http_tokens=optional configures the EC2 instance metadata service to accept optional session tokens. The my_ipvariable ensures that only your current IP address has access to the instances for security purposes. Once executed, Terraform will automatically provision all required resources, establishing a ready-to-use environment for deploying and testing the application.

### Step 2: Deploy the Application
Next, change directory into the application folder, which contains the deployment scripts for both phases of the project. Phase 1 focuses on deploying the vulnerable application to demonstrate how SSRF attacks can be exploited in a misconfigured cloud environment. To deploy the Phase 1 application, run:

'''$ ./deploy_app_clean.sh <EC2_PUBLIC_IP>  <PATH_TO_KEY.pem>'''

This script installs and configures an intentionally vulnerable version of the application on the EC2 instance, enabling access to internal endpoints and metadata services. This setup is used to validate the attack chain, including token capture, metadata exploitation and AWS service access.
Phase 2 represents the updated and secured version of the application, incorporating detection, prevention and deception mechanisms to defend against SSRF attacks. To deploy the Phase 2 application, run:

'''$ ./deploy-defended.sh <EC2_PUBLIC_IP>  <PATH_TO_KEY.pem>'''

This script replaces the vulnerable deployment with a hardened version of the application while keeping the same infrastructure intact. The Phase 2 deployment is used to re‑execute the same attack techniques and validate that the implemented defenses successfully block exploitation and prevent credential or data exfiltration.

### Step 3: Verify Application Access
After deploying the application, verify that it is running correctly by executing the appropriate test script from the same folder.
For Phase 1 (vulnerable application), run:

'''$ ./test_user.sh <APP_PUBLIC_IP>'''

For Phase 2 (defended application), run:

'''$ ./testUser.sh <APP_PUBLIC_IP>'''

These scripts send a test request to the application and validate that the service is reachable. If the application is functioning as expected, the script returns an access token, which is required for subsequent attack and validation steps.

### Step 4: Set Up Proxy for Attack Simulation
Navigate to the proxy_attack folder, which contains the configuration and scripts required to deploy the attack proxy. Deploy the proxy server using Terraform by running:

'''$ terraform deploy -var="KEY_NAME=<KEY>"'''

This command provisions a dedicated EC2 instance that acts as a proxy to simulate malicious traffic and intercept application requests. Once the proxy infrastructure is created, run the deployment script:

'''$ ./deploy_proxy.sh <PROXY_PUBLIC_IP> /path/to/KEY.pem'''

This script configures the proxy server on the EC2 instance, enabling it to forward and observe requests between the user and the application, which is essential for demonstrating token interception and SSRF attack scenarios.

### Step 5: Demonstrate Proxy Capture
From the same folder, run the appropriate demonstration script based on the project phase. For Phase 1 (vulnerable application), execute:

'''$ ./demo.sh <APP_IP> <PROXY_IP>'''

For Phase 2 (defended application), execute:

'''$ ./demoattack.sh <APP_IP> <PROXY_IP>'''

These scripts simulate a scenario where a user accidentally connects to an incorrect port, causing the request to be routed through the proxy instead of directly to the application. In the vulnerable setup, the proxy is able to capture sensitive request data such as access tokens. In the defended application, the proxy still forwards requests to the main server, but the implemented security controls prevent the exposure of real credentials.

### Step 6: Exploit EC2 Metadata
Using the access token obtained in the previous steps, attempt to access the EC2 instance metadata through the application’s vulnerable endpoint by running:

'''$ ./exploit_metadata.sh <APP_PUBLIC_IP> "Bearer <token>"'''

In Phase 1 (vulnerable application), this request successfully reaches the EC2 Instance Metadata Service and returns real IAM credentials associated with the instance. 
In Phase 2 (defended application), the request is intercepted by the security layers and the application responds with fake but structurally valid credentials, ensuring that no real secrets are exposed while still allowing attack behavior to be observed.


### Step 7: Attempt AWS Service Exploitation
Using the credentials obtained from the metadata exploitation step, attempt to access the contents of an AWS S3 bucket by running:

'''$ ./exploit_s3.sh <METADATA_CREDS_JSON> <BUCKET_NAME>'''

In Phase 1 (vulnerable application), the real IAM credentials allow successful authentication to AWS, enabling the attacker to list and read objects stored in the S3 bucket. 
In Phase 2 (defended application), the use of fake credentials causes authentication to fail, preventing any data access while still allowing defenders to observe and log the attempted exploitation.


## Conclusion
This report presented a complete SSRF attack-and-defense lifecycle in a controlled AWS environment, demonstrating both the exploitation of vulnerabilities and the implementation of effective mitigation strategies. By examining real-world attack techniques, including internal network probing, access to metadata services and attempted data exfiltration, this project highlights the practical risks posed by SSRF. The validated defense layers, comprising detection, prevention and deception, successfully neutralized these threats while providing detailed monitoring and forensic visibility. Understanding both offensive and defensive aspects of security is crucial for designing resilient cloud-native systems. The insights gained here emphasize the importance of layered defenses, proactive threat detection and strategic deception in building robust, secure infrastructures capable of withstanding modern attack vectors.

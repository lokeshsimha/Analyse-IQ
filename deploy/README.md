# Deploying Analyse-IQ on AWS (EC2 + S3)

> No AWS account? See [RENDER_VERCEL.md](RENDER_VERCEL.md) for a free, no-credit-card alternative.

Architecture:

- **Backend** (`Backend_Part`, Flask) runs on an **EC2** instance under gunicorn, behind nginx on port 80.
- **Frontend** (`frontendPart/CSV-Analyser`, Vite + React) is built to static files and served from an **S3** static website bucket.
- MongoDB (Atlas), Cloudinary and Groq are external services — their credentials go into `Backend_Part/.env` on the instance.

## 1. Backend on EC2

1. Launch an instance: Ubuntu 24.04 LTS, `t3.micro` (free tier), a new key pair, and a security group allowing
   inbound `22` (your IP only) and `80` (0.0.0.0/0).
2. SSH in: `ssh -i key.pem ubuntu@<public-ip>`
3. Run the setup script (installs Python, nginx, gunicorn service):

   ```bash
   curl -fsSL https://raw.githubusercontent.com/lokeshsimha/Analyse-IQ/main/deploy/ec2_setup.sh | bash
   ```

4. Fill in the generated `/home/ubuntu/Analyse-IQ/Backend_Part/.env` (see `.env.example`), setting at least
   `MONGO_URI`, `SECRET_KEY`, `GROQ_API_KEY`, the `CLOUDINARY_*` values and
   `ALLOWED_ORIGINS=http://<your-s3-website-endpoint>`.
5. Re-run the script (or `sudo systemctl restart analyse-iq`) and check `http://<public-ip>/CSV`.

If MongoDB Atlas is used, add the instance's public IP to the Atlas network access allowlist.

Useful commands: `sudo systemctl status analyse-iq`, `sudo journalctl -u analyse-iq -f`.

## 2. Frontend on S3

1. Create a bucket, disable "Block all public access", and enable **Static website hosting** with both
   *Index document* and *Error document* set to `index.html` (the app is an SPA using client-side routing).
2. Attach a public-read bucket policy:

   ```json
   {
     "Version": "2012-10-17",
     "Statement": [{
       "Effect": "Allow",
       "Principal": "*",
       "Action": "s3:GetObject",
       "Resource": "arn:aws:s3:::YOUR_BUCKET/*"
     }]
   }
   ```

3. Build and upload:

   ```bash
   S3_BUCKET=YOUR_BUCKET VITE_BACKEND_URL=http://<ec2-public-ip>/CSV bash deploy/deploy_frontend_s3.sh
   ```

4. Open the bucket's website endpoint.

## 3. HTTPS and the login cookie

The API returns the auth token in a `jwt` cookie. Browsers only send a cookie across origins
(S3 website → EC2 API) when it is set with `SameSite=None; Secure`, and `Secure` cookies require HTTPS.
So for a working login, one of the following is needed:

- **Recommended:** point a domain at the instance and terminate TLS with certbot
  (`sudo apt install certbot python3-certbot-nginx && sudo certbot --nginx -d api.example.com`),
  put the S3 bucket behind CloudFront (HTTPS), then set in `.env`:
  `COOKIE_SECURE=true`, `COOKIE_SAMESITE=None`, `ALLOWED_ORIGINS=https://<cloudfront-domain>`.
- **Single-origin alternative:** skip S3 and let Flask serve the built frontend — it is already configured
  with `static_folder=../frontendPart/CSV-Analyser/dist`. Build on the instance
  (`VITE_BACKEND_URL=/CSV npm run build`) and keep `COOKIE_SAMESITE=Lax`.

Plain HTTP on both sides works for unauthenticated endpoints but the login session will not persist.

## Cost note

`t3.micro` EC2 and S3 storage/requests fall inside the AWS free tier for the first 12 months;
CloudFront has a perpetual free tier. Stop the instance when unused to avoid charges.

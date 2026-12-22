# Keys come from Infisical (synced to Render), never from the repo. Without a
# key, bookings simply skip the deposit, which keeps local setup and CI simple.
Stripe.api_key = ENV["STRIPE_SECRET_KEY"]

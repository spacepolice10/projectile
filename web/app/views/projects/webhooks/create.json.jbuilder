json.partial! "projects/webhooks/webhook", webhook: @webhook
json.intake_url webhook_intake_url(@webhook.code)

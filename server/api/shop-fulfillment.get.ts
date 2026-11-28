import { serverSupabaseServiceRole } from '#supabase/server'
import webpush from 'web-push'
import type { Database } from '~/types/supabase.types'

export default defineEventHandler(async (event) => {
	const secret = process.env.CRON_SECRET
	if (!secret || getHeader(event, 'authorization') !== `Bearer ${secret}`) {
		throw createError({ statusCode: 401, statusMessage: 'Unauthorized' })
	}

	const client = serverSupabaseServiceRole<Database>(event)
	const config = useRuntimeConfig()
	const { data, error } = await client.rpc('process_shop_fulfillment')
	if (error) throw createError({ statusCode: 500, statusMessage: 'Shop fulfillment job failed' })

	if (data?.length) webpush.setVapidDetails('mailto:you@example.com', config.public.publicVapid, config.privateVapid)
	await Promise.all((data ?? []).map(async ({ recipient, pending }) => {
		const { data: subscriptions, error: subscriptionError } = await client.from('push_subscriptions')
			.select('endpoint, p256dh, auth').eq('user_id', recipient)
		if (subscriptionError) throw subscriptionError
		const payload = JSON.stringify({
			title: 'Shop reminder',
			body: pending === 1 ? 'You have a Shop item to complete.' : 'You have Shop items to complete.',
			tag: 'shop-weekly-reminder',
			url: '/#/shop?view=owed',
		})
		await Promise.allSettled((subscriptions ?? []).map(async ({ endpoint, p256dh, auth }) => {
			try {
				await webpush.sendNotification({ endpoint, keys: { p256dh, auth } }, payload)
			} catch (error) {
				const status = (error as { statusCode?: number }).statusCode
				if (status === 404 || status === 410) await client.from('push_subscriptions').delete().eq('endpoint', endpoint)
				else console.error('Shop reminder push failed:', status)
			}
		}))
	}))
	return { reminders: data?.length ?? 0 }
})

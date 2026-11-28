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

	const { data: expirations, error: queueError } = await client.from('shop_expiry_notifications')
		.select('*').is('sent_at', null).order('created_at').limit(100)
	if (queueError) throw createError({ statusCode: 500, statusMessage: 'Could not load expiry notifications' })

	if (data?.length || expirations?.length) {
		webpush.setVapidDetails('mailto:you@example.com', config.public.publicVapid, config.privateVapid)
	}

	async function send(recipient: string, message: { title: string; body: string; tag: string; url: string }) {
		const { data: subscriptions, error: subscriptionError } = await client.from('push_subscriptions')
			.select('endpoint, p256dh, auth').eq('user_id', recipient)
		if (subscriptionError) throw subscriptionError
		const payload = JSON.stringify(message)
		const results = await Promise.allSettled((subscriptions ?? []).map(async ({ endpoint, p256dh, auth }) => {
			try {
				await webpush.sendNotification({ endpoint, keys: { p256dh, auth } }, payload)
			} catch (cause) {
				const status = (cause as { statusCode?: number }).statusCode
				if (status !== 404 && status !== 410) throw cause
				await client.from('push_subscriptions').delete().eq('endpoint', endpoint)
			}
		}))
		return results.every((result) => result.status === 'fulfilled')
	}

	const results = await Promise.allSettled([
		...(data ?? []).map(({ recipient, pending }) => send(recipient, {
			title: 'Shop reminder',
			body: pending === 1 ? 'You have a Shop item to complete.' : 'You have Shop items to complete.',
			tag: 'shop-weekly-reminder',
			url: '/#/shop?view=owed',
		})),
		...(expirations ?? []).map(async (item) => {
			const buyer = item.recipient_role === 'buyer'
			const amount = item.amount.toLocaleString('en-US').replace(/,/g, ' ')
			const sent = await send(item.recipient, {
				title: buyer ? 'Shop purchase refunded' : 'Shop deadline missed',
				body: buyer
					? `“${item.title}” wasn’t completed in time. ${amount} credits were returned to you.`
					: `The deadline for “${item.title}” expired. You lost ${amount} credits.`,
				tag: `shop-expired-${item.id}`,
				url: '/#/?inbox=1',
			})
			if (!sent) return false
			const { error: updateError } = await client.from('shop_expiry_notifications')
				.update({ sent_at: new Date().toISOString() }).eq('id', item.id)
			if (updateError) throw updateError
			return true
		}),
	])
	return {
		attempted: results.length,
		failed: results.filter((result) => result.status === 'rejected' || !result.value).length,
	}
})

import { readFileSync, writeFileSync } from 'node:fs'

const page = process.argv[2]
const html = readFileSync(page, 'utf8')
const call = 'engine.startGame({'
if (html.split(call).length !== 2) throw new Error('Godot Web startup call changed')

// Keep Godot's generated shell. Take the lock before the engine copies IndexedDB into user://.
const startup = `function startSkybolt(options) {
			if (!navigator.locks) {
				return engine.startGame({ ...options, persistentPaths: [] });
			}
			const profile = 'skybolt-profile:' + new URL('.', location.href).pathname;
			return new Promise((resolve, reject) => {
				navigator.locks.request(profile, { ifAvailable: true }, async (lock) => {
					if (!lock) {
						throw new Error('Skybolt is already open in another tab. Return to that tab, or close it and reload here.');
					}
					resolve(await engine.startGame(options));
					// The browser releases the lock when this document is discarded.
					await new Promise(() => {});
				}).catch(reject);
			});
		}
		startSkybolt({`
writeFileSync(page, html.replace(call, startup))

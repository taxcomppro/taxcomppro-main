export function suiteOrigins() {
  const tax = process.env.SUITE_TAX_ORIGIN
  const atlas = process.env.SUITE_ATLAS_ORIGIN
  if (process.env.SUITE_SSO !== '1' || !tax || !atlas || tax === atlas) return null
  try {
    for (const origin of [tax, atlas]) {
      if (!origin.startsWith('https://') || new URL(origin).origin !== origin) return null
    }
    return { tax, atlas }
  } catch { return null }
}

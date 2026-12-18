import Stripe from "stripe";
import { requireDirectChargeAccount } from "@/lib/stripe-direct-connect";
import { NextRequest, NextResponse } from "next/server";
import { auth } from "@/lib/auth";
import { headers } from "next/headers";
import { prisma } from "@/lib/prisma";

// DELETE /api/seller/listings/[id]
export async function DELETE(
  req: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });

  const { id } = await params;

  // Verify ownership
  const listing = await prisma.marketplaceListing.findUnique({
    where: { id },
    select: { userId: true },
  });

  if (!listing) return NextResponse.json({ error: "Not found" }, { status: 404 });
  if (listing.userId !== session.user.id && session.user.role !== "ADMIN") {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  await prisma.marketplaceListing.delete({ where: { id } });

  return NextResponse.json({ success: true });
}

export async function PATCH(req: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  const { id } = await params;
  const listing = await prisma.marketplaceListing.findUnique({ where: { id }, include: { user: { select: { stripeAccountId: true } } } });
  if (!listing) return NextResponse.json({ error: "Not found" }, { status: 404 });
  if (listing.userId !== session.user.id) return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  const body = await req.json().catch(() => null);
  if (!body || typeof body.title !== "string" || !body.title.trim() || body.title.length > 200 ||
      typeof body.description !== "string" || body.description.length > 20000 ||
      !["SERVICE", "PRODUCT", "NETWORK", "TRAINING"].includes(body.category) ||
      (body.price !== null && (typeof body.price !== "number" || !Number.isFinite(body.price) || body.price < 0))) {
    return NextResponse.json({ error: "Enter a valid title, description, category and price." }, { status: 400 });
  }
  if (body.price > 0 && body.price !== listing.price) {
    try {
      if (!process.env.STRIPE_SECRET_KEY) throw new Error("Payment setup is unavailable.");
      await requireDirectChargeAccount(new Stripe(process.env.STRIPE_SECRET_KEY), listing.user.stripeAccountId);
    } catch (error) {
      return NextResponse.json({ error: error instanceof Error ? error.message : "Connect Stripe before setting a paid price." }, { status: 409 });
    }
  }
  const updated = await prisma.marketplaceListing.update({ where: { id, userId: session.user.id }, data: {
    title: body.title.trim(), description: body.description.trim(), category: body.category, price: body.price,
  } });
  return NextResponse.json(updated);
}

'use client';

import { motion } from 'framer-motion';
import { AudiencePaths } from '@/components/landing/AudiencePaths';
import { BranchNetwork } from '@/components/landing/BranchNetwork';
import { CinematicHero } from '@/components/landing/CinematicHero';
import { FaqSection } from '@/components/landing/FaqSection';
import { FeatureGrid } from '@/components/landing/FeatureGrid';
import { FinalCta } from '@/components/landing/FinalCta';
import { LandingFooter } from '@/components/landing/LandingFooter';
import { LandingNav } from '@/components/landing/LandingNav';
import { OperationsFlow } from '@/components/landing/OperationsFlow';
import { PaymentsSection } from '@/components/landing/PaymentsSection';
import { ProductShowcase } from '@/components/landing/ProductShowcase';
import { RevealSection } from '@/components/landing/RevealSection';
import { ScrollStory } from '@/components/landing/ScrollStory';
import { StatsStrip } from '@/components/landing/StatsStrip';
import { TestimonialsSection } from '@/components/landing/TestimonialsSection';

export function LandingPage() {
  return (
    <motion.div
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      transition={{ duration: 0.6, ease: [0.16, 1, 0.3, 1] }}
      className="landing-page relative min-h-screen bg-page text-stone-900 selection:bg-brand/20"
    >
      <LandingNav />

      <main>
        <CinematicHero />
        <ScrollStory />
        <StatsStrip />
        <OperationsFlow />

        <RevealSection variant="curtain">
          <ProductShowcase />
        </RevealSection>

        <RevealSection variant="wipe">
          <PaymentsSection />
        </RevealSection>

        <BranchNetwork />

        <RevealSection variant="wipe">
          <FeatureGrid />
        </RevealSection>

        <TestimonialsSection />

        <RevealSection variant="fade">
          <AudiencePaths />
        </RevealSection>

        <FaqSection />
        <FinalCta />
        <LandingFooter />
      </main>
    </motion.div>
  );
}

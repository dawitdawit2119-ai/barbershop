package com.barbershop.ai;

import org.springframework.stereotype.Component;

import java.util.List;

/** Default: LLM off. Keyword planner handles routing until an LLM is deliberately plugged in. */
@Component
public class DisabledAiLlmClient implements AiLlmClient {

    @Override
    public boolean isEnabled() {
        return false;
    }

    @Override
    public List<String> proposeTools(String prompt, List<AiToolDescriptor> catalog) {
        return List.of();
    }
}

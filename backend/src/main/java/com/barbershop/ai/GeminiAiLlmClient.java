package com.barbershop.ai;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Primary;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestTemplate;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/**
 * Live Google Gemini LLM client implementation for intelligent tool selection.
 */
@Component
@Primary
public class GeminiAiLlmClient implements AiLlmClient {

    private static final Logger log = LoggerFactory.getLogger(GeminiAiLlmClient.class);

    private final String apiKey;
    private final String modelName;
    private final boolean enabled;
    private final RestTemplate restTemplate;
    private final ObjectMapper objectMapper;

    public GeminiAiLlmClient(
            @Value("${gemini.api-key:}") String apiKey,
            @Value("${gemini.model:gemini-1.5-flash}") String modelName,
            @Value("${gemini.enabled:true}") boolean enabled) {

        this.apiKey = apiKey != null ? apiKey.trim() : "";
        this.modelName = modelName != null ? modelName.trim() : "gemini-1.5-flash";
        this.enabled = enabled && !this.apiKey.isBlank();
        this.restTemplate = new RestTemplate();
        this.objectMapper = new ObjectMapper();
    }

    @Override
    public boolean isEnabled() {
        return enabled;
    }

    @Override
    public List<String> proposeTools(String prompt, List<AiToolDescriptor> catalog) {
        if (!isEnabled() || prompt == null || prompt.isBlank() || catalog == null || catalog.isEmpty()) {
            return List.of();
        }

        try {
            StringBuilder toolList = new StringBuilder();
            for (AiToolDescriptor d : catalog) {
                toolList.append("- ").append(d.getName()).append(": ").append(d.getDescription()).append("\n");
            }

            String systemInstructions = "You are an AI tool selector for Kemekem Barbershop OS. " +
                    "Given the available tools:\n" + toolList +
                    "\nSelect only the exact tool names required to answer the user prompt. " +
                    "Respond ONLY with a JSON array of tool name strings, for example: [\"revenue\", \"queue\"]. " +
                    "If no tools match, respond with [].";

            String url = "https://generativelanguage.googleapis.com/v1beta/models/" + modelName + ":generateContent?key=" + apiKey;

            Map<String, Object> requestBody = Map.of(
                    "contents", List.of(
                            Map.of("parts", List.of(
                                    Map.of("text", systemInstructions + "\n\nUser Prompt: " + prompt)
                            ))
                    )
            );

            HttpHeaders headers = new HttpHeaders();
            headers.setContentType(MediaType.APPLICATION_JSON);

            HttpEntity<Map<String, Object>> entity = new HttpEntity<>(requestBody, headers);
            String responseStr = restTemplate.postForObject(url, entity, String.class);

            if (responseStr != null) {
                JsonNode root = objectMapper.readTree(responseStr);
                JsonNode textNode = root.path("candidates").path(0).path("content").path("parts").path(0).path("text");
                if (!textNode.isMissingNode()) {
                    String rawText = textNode.asText().trim();
                    if (rawText.startsWith("```json")) {
                        rawText = rawText.replace("```json", "").replace("```", "").trim();
                    } else if (rawText.startsWith("```")) {
                        rawText = rawText.replace("```", "").trim();
                    }

                    JsonNode jsonArray = objectMapper.readTree(rawText);
                    if (jsonArray.isArray()) {
                        List<String> proposed = new ArrayList<>();
                        for (JsonNode elem : jsonArray) {
                            String toolName = elem.asText();
                            for (AiToolDescriptor d : catalog) {
                                if (d.getName().equalsIgnoreCase(toolName)) {
                                    proposed.add(d.getName());
                                    break;
                                }
                            }
                        }
                        return proposed;
                    }
                }
            }
        } catch (Exception e) {
            log.warn("Gemini API tool proposal failed, falling back to keyword planner: {}", e.getMessage());
        }

        return List.of();
    }
}

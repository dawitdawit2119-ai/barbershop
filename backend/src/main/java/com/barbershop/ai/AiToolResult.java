package com.barbershop.ai;

import lombok.Builder;
import lombok.Data;

import java.util.Collections;
import java.util.Map;

/** Structured tool output — safe for keyword answers today and LLM function results later. */
@Data
@Builder
public class AiToolResult {
    private String tool;
    private boolean ok;
    private String summary;
    @Builder.Default
    private Map<String, Object> data = Collections.emptyMap();
    private String error;

    public static AiToolResult success(String tool, String summary, Map<String, Object> data) {
        return AiToolResult.builder()
                .tool(tool)
                .ok(true)
                .summary(summary)
                .data(data != null ? data : Collections.emptyMap())
                .build();
    }

    public static AiToolResult failure(String tool, String error) {
        return AiToolResult.builder()
                .tool(tool)
                .ok(false)
                .summary(error)
                .error(error)
                .build();
    }
}

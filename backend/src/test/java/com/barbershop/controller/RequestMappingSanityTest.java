package com.barbershop.controller;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.config.BeanDefinition;
import org.springframework.context.annotation.ClassPathScanningCandidateComponentProvider;
import org.springframework.context.support.StaticApplicationContext;
import org.springframework.core.type.filter.AnnotationTypeFilter;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;

import java.lang.reflect.Constructor;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertFalse;

/**
 * Registers every {@link RestController} into a bare {@link RequestMappingHandlerMapping}.
 * <p>
 * Spring refuses to start when two handler methods share an identical route (an
 * "Ambiguous mapping"). The Docker-backed integration tests would catch that, but they are
 * skipped on machines without Docker, so this cheap test guards the whole route table on
 * every CI run. Controllers are instantiated with null dependencies: only their annotations
 * are inspected, no handler is invoked.
 */
class RequestMappingSanityTest {

    @Test
    void noAmbiguousRequestMappingsAcrossControllers() {
        List<Class<?>> controllers = scanControllers("com.barbershop");
        assertFalse(controllers.isEmpty(), "expected to find REST controllers on the classpath");

        StaticApplicationContext ctx = new StaticApplicationContext();
        for (Class<?> type : controllers) {
            ctx.getBeanFactory().registerSingleton(type.getName(), blankInstance(type));
        }
        ctx.refresh();

        RequestMappingHandlerMapping mapping = new RequestMappingHandlerMapping();
        mapping.setApplicationContext(ctx);
        assertDoesNotThrow(mapping::afterPropertiesSet,
                "duplicate route detected — two controllers map the same method + path");
        assertFalse(mapping.getHandlerMethods().isEmpty());
    }

    private static List<Class<?>> scanControllers(String basePackage) {
        ClassPathScanningCandidateComponentProvider scanner =
                new ClassPathScanningCandidateComponentProvider(false);
        scanner.addIncludeFilter(new AnnotationTypeFilter(RestController.class));
        List<Class<?>> result = new ArrayList<>();
        for (BeanDefinition def : scanner.findCandidateComponents(basePackage)) {
            try {
                result.add(Class.forName(def.getBeanClassName()));
            } catch (ClassNotFoundException e) {
                throw new IllegalStateException(e);
            }
        }
        return result;
    }

    private static Object blankInstance(Class<?> type) {
        try {
            Constructor<?> ctor = type.getDeclaredConstructors()[0];
            ctor.setAccessible(true);
            return ctor.newInstance(new Object[ctor.getParameterCount()]);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("cannot instantiate " + type.getName(), e);
        }
    }
}

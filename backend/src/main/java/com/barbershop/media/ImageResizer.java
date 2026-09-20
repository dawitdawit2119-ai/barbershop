package com.barbershop.media;

import javax.imageio.ImageIO;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;

public class ImageResizer {

    public static byte[] createThumbnail(byte[] originalImageBytes, int targetWidth) throws Exception {
        try (InputStream is = new ByteArrayInputStream(originalImageBytes)) {
            BufferedImage originalImage = ImageIO.read(is);
            if (originalImage == null) {
                return originalImageBytes;
            }

            int targetHeight = (int) (((double) originalImage.getHeight() / originalImage.getWidth()) * targetWidth);
            BufferedImage resizedImage = new BufferedImage(targetWidth, targetHeight, BufferedImage.TYPE_INT_RGB);
            Graphics2D g = resizedImage.createGraphics();
            g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
            g.drawImage(originalImage, 0, 0, targetWidth, targetHeight, null);
            g.dispose();

            ByteArrayOutputStream baos = new ByteArrayOutputStream();
            ImageIO.write(resizedImage, "jpg", baos);
            return baos.toByteArray();
        }
    }
}

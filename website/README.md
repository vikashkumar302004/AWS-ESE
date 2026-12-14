# KIET Information Technology department website

[Production](https://d2pm9fqd2amfl8.cloudfront.net/) · [Staging](https://d1ldavvdi29fnj.cloudfront.net/) · [CampusFlow pipeline](../README.md)

I built this academic demonstration for my B.Tech DevOps end-semester project. I used HTML, CSS and vanilla JavaScript to present the department's programmes, faculty, labs, student clubs and achievements. KIET maintains its official website separately.

## How I preview a change

I open [index.html](index.html) for a quick preview. To test the release layout, I run `npm ci` and `npm run build` from the repository root and open `dist/index.html`.

| File | What I change here |
| --- | --- |
| [index.html](index.html) | Page content, links and section structure |
| [style.css](style.css) | Typography, layout and responsive styles |
| [script.js](script.js) | Menu behaviour and page interactions |
| [assets/](assets/) | Local copies of the logo, campus photographs, faculty portraits and other images |

Before I approve a release, I check the mobile menu, section links, images and contact information on staging. I compare the revision in the page source with the commit shown by CodePipeline.

## Sources and credits

I used KIET's published department information and credited the university as the source of the logo, photographs and club marks. I kept the images in this folder so the site can serve them through CloudFront.

- [KIET University](https://www.kiet.edu/)
- [B.Tech Information Technology](https://www.kiet.edu/programs/b-tech/it/)
- [IT faculty](https://www.kiet.edu/programs/engineering/it/faculty/)
- [KIET contact information](https://www.kiet.edu/contact-us/)

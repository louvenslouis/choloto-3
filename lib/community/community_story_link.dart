const communityStoryRouteName = 'CommunityStories';
const communityStoryPath = '/community';

Uri communityStoryShareUri(String storyId) =>
    Uri.https('app.choloto.com', communityStoryPath, {'story': storyId});
